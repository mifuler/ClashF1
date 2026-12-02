import 'dart:io';
import 'dart:convert';
import 'package:yaml/yaml.dart' as parser;
import 'dart:typed_data';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/subscription_url.dart';
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import 'clash_config.dart';

part 'generated/profile.freezed.dart';
part 'generated/profile.g.dart';

@freezed
abstract class SubscriptionInfo with _$SubscriptionInfo {
  const factory SubscriptionInfo({
    @Default(0) int upload,
    @Default(0) int download,
    @Default(0) int total,
    @Default(0) int expire,
  }) = _SubscriptionInfo;

  factory SubscriptionInfo.fromJson(Map<String, Object?> json) =>
      _$SubscriptionInfoFromJson(json);

  factory SubscriptionInfo.formHString(String? info) {
    if (info == null) return const SubscriptionInfo();
    final list = info.split(';');
    final Map<String, int?> map = {};
    for (final i in list) {
      final keyValue = i.trim().split('=');
      map[keyValue[0]] = int.tryParse(keyValue[1]);
    }
    return SubscriptionInfo(
      upload: map['upload'] ?? 0,
      download: map['download'] ?? 0,
      total: map['total'] ?? 0,
      expire: map['expire'] ?? 0,
    );
  }
}

@freezed
abstract class Profile with _$Profile {
  const factory Profile({
    required int id,
    @Default('') String label,
    String? currentGroupName,
    @Default('') String url,
    DateTime? lastUpdateDate,
    required Duration autoUpdateDuration,
    SubscriptionInfo? subscriptionInfo,
    @Default(true) bool autoUpdate,
    @Default({}) Map<String, String> selectedMap,
    @Default({}) Set<String> unfoldSet,
    @Default(OverwriteType.standard) OverwriteType overwriteType,
    int? scriptId,
    int? order,
  }) = _Profile;

  factory Profile.fromJson(Map<String, Object?> json) =>
      _$ProfileFromJson(json);

  factory Profile.normal({String? label, String url = ''}) {
    final id = snowflake.id;
    return Profile(
      label: label ?? '',
      url: url,
      id: id,
      autoUpdateDuration: defaultUpdateDuration,
    );
  }
}

@freezed
abstract class ProfileRuleLink with _$ProfileRuleLink {
  const factory ProfileRuleLink({
    int? profileId,
    required int ruleId,
    RuleScene? scene,
    String? order,
  }) = _ProfileRuleLink;
}

extension ProfileRuleLinkExt on ProfileRuleLink {
  String get key {
    final splits = <String?>[
      profileId?.toString(),
      ruleId.toString(),
      scene?.name,
    ];
    return splits.where((item) => item != null).join('_');
  }
}

// @freezed
// abstract class Overwrite with _$Overwrite {
//   const factory Overwrite({
//     @Default(OverwriteType.standard) OverwriteType type,
//     @Default(StandardOverwrite()) StandardOverwrite standardOverwrite,
//     @Default(ScriptOverwrite()) ScriptOverwrite scriptOverwrite,
//   }) = _Overwrite;
//
//   factory Overwrite.fromJson(Map<String, Object?> json) =>
//       _$OverwriteFromJson(json);
// }

@freezed
abstract class StandardOverwrite with _$StandardOverwrite {
  const factory StandardOverwrite({
    @Default([]) List<Rule> addedRules,
    @Default([]) List<int> disabledRuleIds,
  }) = _StandardOverwrite;

  factory StandardOverwrite.fromJson(Map<String, Object?> json) =>
      _$StandardOverwriteFromJson(json);
}

@freezed
abstract class ScriptOverwrite with _$ScriptOverwrite {
  const factory ScriptOverwrite({int? scriptId}) = _ScriptOverwrite;

  factory ScriptOverwrite.fromJson(Map<String, Object?> json) =>
      _$ScriptOverwriteFromJson(json);
}

extension ProfilesExt on List<Profile> {
  Profile? getProfile(int? profileId) {
    final index = indexWhere((profile) => profile.id == profileId);
    return index == -1 ? null : this[index];
  }

  String _getLabel(String label, int id) {
    final realLabel = label.takeFirstValid([id.toString()]);
    final hasDup =
        indexWhere(
          (element) => element.label == realLabel && element.id != id,
        ) !=
        -1;
    if (hasDup) {
      return _getLabel(utils.getOverwriteLabel(realLabel), id);
    } else {
      return label;
    }
  }

  Profile optimizeLabel(Profile profile) {
    return profile.copyWith(label: _getLabel(profile.label, profile.id));
  }
}

extension ProfileExtension on Profile {
  ProfileType get type =>
      url.isEmpty == true ? ProfileType.file : ProfileType.url;

  bool get realAutoUpdate => url.isEmpty == true ? false : autoUpdate;

  String get realLabel => label.takeFirstValid([id.toString()]);

  String get fileName => '$id.yaml';

  String get updatingKey => 'profile_$id';

  Future<Profile?> checkAndUpdateAndCopy() async {
    final mFile = await _getFile(false);
    final isExists = await mFile.exists();
    if (isExists || url.isEmpty) {
      return null;
    }
    return update();
  }

  Future<File> _getFile([bool autoCreate = true]) async {
    final path = await appPath.getProfilePath(id.toString());
    final file = File(path);
    final isExists = await file.exists();
    if (!isExists && autoCreate) {
      return file.create(recursive: true);
    }
    return file;
    // final oldPath = await appPath.getProfilePath(id);
    // final newPath = await appPath.getProfilePath(fileName);
    // final oldFile = oldPath == newPath ? null : File(oldPath);
    // final oldIsExists = await oldFile?.exists() ?? false;
    // if (oldIsExists) {
    //   return await oldFile!.rename(newPath);
    // }
    // final file = File(newPath);
    // final isExists = await file.exists();
    // if (!isExists && autoCreate) {
    //   return await file.create(recursive: true);
    // }
    // return file;
  }

  Future<File> get file async {
    return _getFile();
  }

  Future<Profile> update() async {
    final resolvedUrl = resolveSubscriptionUrl(url);
    if (resolvedUrl == null) {
      throw currentAppLocalizations.profileUrlInvalidValidationDesc;
    }
    final response = await request.getFileResponseForUrl(
      resolvedUrl,
      redactUrl: true,
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('Empty subscription response');
    }
    commonPrint.log('Subscription HTTP ${response.statusCode}: ${bytes.length} bytes');
    final disposition = response.headers.value('content-disposition');
    final userinfo = response.headers.value('subscription-userinfo');
    return copyWith(
      label: label.takeFirstValid([
        utils.getFileNameForDisposition(disposition),
        id.toString(),
      ]),
      subscriptionInfo: SubscriptionInfo.formHString(userinfo),
    ).saveFile(bytes);
  }

  Future<Profile> saveFile(Uint8List bytes) async {
    final path = await appPath.tempFilePath;
    final tempFile = File(path);
    try {
      await tempFile.safeWriteAsBytes(filterProfileNodes(bytes));
      final message = await coreController.validateConfig(path);
      if (message.isNotEmpty) throw message;
      final mFile = await file;
      await tempFile.copy(mFile.path);
      return copyWith(lastUpdateDate: DateTime.now());
    } finally {
      await tempFile.safeDelete();
    }
  }

  Future<Profile> saveFileWithPath(String path) async {
    return saveFile(await File(path).readAsBytes());
  }
}


// Only filter display names, never the server address.
bool isClashF1BlockedNode(String name) {
  name = String.fromCharCodes(name.runes.map((c) =>
      c >= 0xFF01 && c <= 0xFF5E ? c - 0xFEE0 : c))
      .replaceAll(RegExp(r'[\u200B-\u200F\u2060\uFEFF]'), '')
      .replaceAll('。', '.')
      .replaceAll('｡', '.');
  if (name.contains('官网')) return true;
  if (RegExp(r'\.[a-z]{2,}(?![a-z0-9-])', caseSensitive: false).hasMatch(name)) {
    return true;
  }
  for (final m in RegExp(r'(?<![0-9])(?:[0-9]{1,3}\.){3}[0-9]{1,3}(?![0-9])').allMatches(name)) {
    if (InternetAddress.tryParse(m.group(0)!) != null) return true;
  }
  for (final m in RegExp(r'[0-9a-fA-F:]{2,}').allMatches(name)) {
    final candidate = m.group(0)!;
    if (candidate.contains(':') && InternetAddress.tryParse(candidate) != null) return true;
  }
  return false;
}

Object? _mutableYaml(Object? value) {
  if (value is Map) {
    return <Object?, Object?>{
      for (final entry in value.entries) entry.key: _mutableYaml(entry.value),
    };
  }
  if (value is List) return value.map(_mutableYaml).toList();
  return value;
}

Uint8List filterProfileNodes(Uint8List bytes) {
  final config = _mutableYaml(parser.loadYaml(utf8.decode(bytes)));
  if (config is! Map) throw const FormatException('Invalid configuration');
  final nodes = config['proxies'];
  final providers = config['proxy-providers'];
  final providerCount = providers is Map ? providers.length : 0;
  final groupsBefore = config['proxy-groups'];
  final groupCount = groupsBefore is List ? groupsBefore.length : 0;
  final originalCount = nodes is List ? nodes.length : 0;
  commonPrint.log('Profile received: $originalCount inline nodes, $groupCount groups, $providerCount providers');
  if (nodes is! List) return bytes;
  final removed = <String>{};
  nodes.removeWhere((node) {
    if (node is! Map || node['name'] is! String) return false;
    final name = node['name'] as String;
    if (!isClashF1BlockedNode(name)) return false;
    removed.add(name);
    return true;
  });
  commonPrint.log('Profile filter: ${removed.length} unique names removed, ${nodes.length} inline nodes retained');
  if (removed.isEmpty) return bytes;
  final groups = config['proxy-groups'];
  if (groups is List) {
    for (final group in groups) {
      if (group is Map && group['proxies'] is List) {
        (group['proxies'] as List).removeWhere(removed.contains);
      }
    }
  }
  return Uint8List.fromList(utf8.encode(yaml.encode(config)));
}
