import 'dart:convert';
import 'package:fl_clash/common/subscription_url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const url = 'https://example.com/sub?token=abc%2B123&format=clash';
  test('accepts normal URLs unchanged', () {
    expect(resolveSubscriptionUrl(url), url);
    expect(resolveSubscriptionUrl('http://example.com/sub'), 'http://example.com/sub');
  });
  test('decodes standard and unpadded URL-safe Base64', () {
    expect(resolveSubscriptionUrl(base64.encode(utf8.encode(url))), url);
    final encoded = base64Url.encode(utf8.encode(url)).replaceAll('=', '');
    expect(resolveSubscriptionUrl(encoded), url);
    expect(resolveSubscriptionUrl(encoded.substring(0, 8) + '\n' + encoded.substring(8)), url);
  });
  test('rejects invalid Base64, non-URL payloads, and unsupported schemes', () {
    for (final input in ['', 'bad#base64', 'YWJj', 'https://', base64.encode(utf8.encode('file:///etc/passwd'))]) {
      expect(resolveSubscriptionUrl(input), isNull);
    }
  });
}
