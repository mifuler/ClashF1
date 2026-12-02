import 'dart:convert';

/// Accepts a direct HTTP(S) URL or its standard/URL-safe Base64 encoding.
/// The original input is stored unchanged; only network requests use this result.
String? resolveSubscriptionUrl(String input) {
  bool isHttpUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty &&
        !RegExp(r'\s').hasMatch(value);
  }

  final value = input.trim();
  if (isHttpUrl(value)) return value;
  final encoded = value.replaceAll(RegExp(r'\s+'), '');
  if (encoded.isEmpty || !RegExp(r'^[A-Za-z0-9+/_-]+={0,2}$').hasMatch(encoded)) {
    return null;
  }
  try {
    final decoded = utf8.decode(base64.decode(base64.normalize(encoded))).trim();
    return isHttpUrl(decoded) ? decoded : null;
  } on FormatException {
    return null;
  }
}
