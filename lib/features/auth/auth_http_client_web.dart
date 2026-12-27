import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

/// Creates an HTTP client on Flutter Web with `withCredentials = true` so the
/// backend's `httpOnly` `refreshToken` cookie is sent and persisted.
http.Client createAuthHttpClient() => BrowserClient()..withCredentials = true;
