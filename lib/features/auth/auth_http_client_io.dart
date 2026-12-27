import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// Creates an HTTP client on mobile/desktop that persists the `refreshToken`
/// cookie returned by `/api/auth/login` and `/api/auth/refresh-token`.
http.Client createAuthHttpClient() => _CookieAwareIoClient();

class _CookieAwareIoClient extends http.BaseClient {
  _CookieAwareIoClient()
    : _rawClient = HttpClient()
        ..connectionTimeout = const Duration(seconds: 10) {
    _inner = IOClient(_rawClient);
  }

  final HttpClient _rawClient;
  late final IOClient _inner;
  final Map<String, String> _cookies = {};

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (_cookies.isNotEmpty) {
      request.headers['cookie'] = _cookies.entries
          .map((e) => '${e.key}=${e.value}')
          .join('; ');
    }

    final response = await _inner.send(request);
    final setCookie = response.headers['set-cookie'];
    if (setCookie != null && setCookie.isNotEmpty) {
      _captureSetCookie(setCookie);
    }
    return response;
  }

  void _captureSetCookie(String header) {
    // Handles single or comma-joined Set-Cookie headers.
    final matches = RegExp(r'(?:^|,\s*)([A-Za-z0-9_.-]+)=([^;,\s]*)')
        .allMatches(header);
    for (final m in matches) {
      final name = m.group(1);
      final value = m.group(2) ?? '';
      if (name == null) continue;
      if (name.toLowerCase() == 'path' ||
          name.toLowerCase() == 'expires' ||
          name.toLowerCase() == 'max-age' ||
          name.toLowerCase() == 'samesite' ||
          name.toLowerCase() == 'domain') {
        continue;
      }
      if (value.isEmpty) {
        _cookies.remove(name);
      } else {
        _cookies[name] = value;
      }
    }
  }

  @override
  void close() {
    _inner.close();
    _rawClient.close(force: true);
  }
}
