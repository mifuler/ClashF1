import 'dart:convert';
import 'dart:typed_data';

import 'package:fl_clash/models/profile.dart';
import 'package:fl_clash/models/core.dart';
import 'package:fl_clash/common/task.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

void main() {
  test('hides runtime provider nodes, group names and selected names', () {
    final input = ProxiesData(
      all: ['选择', '一元机场.VIP', '日本 01', '官网组'],
      proxies: {
        '选择': {'name': '选择', 'type': 'Selector', 'all': ['一元机场.VIP', '日本 01', '官网组'], 'now': '一元机场.VIP'},
        '一元机场.VIP': {'name': '一元机场.VIP', 'type': 'Shadowsocks'},
        '日本 01': {'name': '日本 01', 'type': 'Shadowsocks'},
        '官网组': {'name': '官网组', 'type': 'Selector', 'all': ['日本 01']},
      },
    );
    final filtered = filterVisibleProxies(input);
    expect(filtered.all, ['选择', '日本 01']);
    expect(filtered.proxies.keys, ['选择', '日本 01']);
    expect(filtered.proxies['选择']['all'], ['日本 01']);
    expect(filtered.proxies['选择']['now'], '');
    expect(input.proxies['选择']['now'], '一元机场.VIP');
  });
  test('matches domain suffixes, IP literals and Chinese official site markers', () {
    for (final name in ['官网入口', '续费 example.vg', '请访问 .com', '1.2.3.4', '[2001:db8::1]', 'foo.NET', '一元机场.VIP', '一元机场．ＶＩＰ', '一元机场。VIP']) {
      expect(isClashF1BlockedNode(name), isTrue, reason: name);
    }
    for (final name in ['日本 01', '香港 2.0', 'US-01', '999.999.999.999']) {
      expect(isClashF1BlockedNode(name), isFalse, reason: name);
    }
  });
  test('removes nodes from stored YAML and proxy groups, preserves servers', () {
    final input = Uint8List.fromList(utf8.encode('''
proxies:
  - {name: "官网 example.vg", type: ss, server: "127.0.0.1", port: 1}
  - {name: "1.2.3.4", type: ss, server: "server.example.com", port: 2}
  - {name: "日本 01", type: ss, server: "server.example.com", port: 3}
proxy-groups:
  - {name: "选择", type: select, proxies: ["官网 example.vg", "1.2.3.4", "日本 01", DIRECT]}
'''));
    final data = loadYaml(utf8.decode(filterProfileNodes(input))) as YamlMap;
    final proxies = data['proxies'] as YamlList;
    expect(proxies.length, 1);
    expect(proxies.first['name'], '日本 01');
    expect(proxies.first['server'], 'server.example.com');
    expect(data['proxy-groups'][0]['proxies'], ['日本 01', 'DIRECT']);
  });
}
