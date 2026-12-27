import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/models/history.dart';
import '../../core/models/profile.dart';
import 'auth_http_client.dart';

/// User object returned by `/api/auth/login`, `/api/auth/refresh-token`,
/// `/api/auth/me`, and `/api/app/bootstrap`.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
    this.consentAccepted = false,
  });

  final String id;
  final String username;
  final String email;
  final String role;
  final bool consentAccepted;

  AuthUser copyWith({bool? consentAccepted}) => AuthUser(
    id: id,
    username: username,
    email: email,
    role: role,
    consentAccepted: consentAccepted ?? this.consentAccepted,
  );

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: (json['id'] ?? json['_id'] ?? '').toString(),
    username: (json['username'] ?? '').toString(),
    email: (json['email'] ?? '').toString(),
    role: (json['role'] ?? 'user').toString(),
    consentAccepted: json['consentAccepted'] as bool? ?? false,
  );
}

/// Successful response from `/api/auth/login` or `/api/auth/refresh-token`.
class AuthSessionData {
  const AuthSessionData({required this.accessToken, required this.user});

  final String accessToken;
  final AuthUser user;
}

/// Full persisted account state loaded from `/api/app/bootstrap`.
class AppBootstrapData {
  const AppBootstrapData({
    required this.user,
    required this.profiles,
    required this.historyByProfile,
  });

  final AuthUser user;
  final List<Profile> profiles;
  final Map<String, History> historyByProfile;
}

/// Error returned by [AuthApiClient].
class AuthApiException implements Exception {
  const AuthApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;
  final String? code;
  final bool isNetworkError;

  bool get isUnverified => statusCode == 403;
  bool get isRateLimited => statusCode == 429;
  bool get isEmailNotConfigured =>
      statusCode == 503 || code == 'EMAIL_NOT_CONFIGURED';
  bool get isEmailDeliveryFailed =>
      statusCode == 502 || code == 'EMAIL_DELIVERY_FAILED';

  @override
  String toString() => message;
}

/// Client for the Khatty Node/Express/MongoDB backend (`/api/*`).
class AuthApiClient {
  AuthApiClient({required String baseUrl, http.Client? client})
    : baseUrl = _normalizeBaseUrl(baseUrl),
      _client = client ?? createAuthHttpClient();

  final String baseUrl;
  final http.Client _client;

  static String get defaultBaseUrl {
    const defined = String.fromEnvironment('KHATTY_API_URL');
    if (defined.isNotEmpty) return _normalizeBaseUrl(defined);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3036';
    }
    return 'http://localhost:3036';
  }

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Future<bool> checkHealth() async {
    try {
      final res = await _client
          .get(_uri('/api/health'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return false;
      final body = _tryDecode(res.body);
      return body?['status'] == 'OK';
    } catch (_) {
      return false;
    }
  }

  /// `POST /api/auth/register` -> `201 { message }`
  Future<String> register({
    required String username,
    required String email,
    required String password,
  }) async {
    final json = await _sendJson(
      'POST',
      '/api/auth/register',
      payload: {
        'username': username.trim(),
        'email': email.trim(),
        'password': password,
      },
    );
    return (json['message'] ??
            'Account created. Please check your email for your verification code.')
        .toString();
  }

  /// `POST /api/auth/verify-email` -> `200 { message }`
  Future<String> verifyEmail({String? email, required String token}) async {
    final json = await _sendJson(
      'POST',
      '/api/auth/verify-email',
      payload: {
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        'token': extractTokenInput(token),
      },
    );
    return (json['message'] ?? 'Email verified successfully.').toString();
  }

  /// `POST /api/auth/resend-verification` -> `200 { message }`
  Future<String> resendVerification({required String email}) async {
    final json = await _sendJson(
      'POST',
      '/api/auth/resend-verification',
      payload: {'email': email.trim()},
    );
    return (json['message'] ?? 'Verification code sent.').toString();
  }

  /// Extracts the code/token whether the user pastes a 6-digit code or a URL.
  static String extractTokenInput(String raw) {
    final trimmed = raw.trim();
    if (trimmed.contains('token=')) {
      final parsed = Uri.tryParse(trimmed);
      final fromQuery = parsed?.queryParameters['token'];
      if (fromQuery != null && fromQuery.trim().isNotEmpty) {
        return fromQuery.trim();
      }
    }
    return trimmed;
  }

  /// `POST /api/auth/login` -> `200 { accessToken, user }`
  Future<AuthSessionData> login({
    required String email,
    required String password,
  }) async {
    final json = await _sendJson(
      'POST',
      '/api/auth/login',
      payload: {'email': email.trim(), 'password': password},
    );
    return _parseSession(json);
  }

  /// `POST /api/auth/refresh-token` -> `200 { accessToken, user }`
  Future<AuthSessionData> refreshToken() async {
    final json = await _sendJson(
      'POST',
      '/api/auth/refresh-token',
      payload: const {},
    );
    return _parseSession(json);
  }

  /// `POST /api/auth/logout` -> `200 { message }`
  Future<void> logout() async {
    await _sendJson('POST', '/api/auth/logout', payload: const {});
  }

  /// `POST /api/auth/forgot-password` -> `200 { message }`
  Future<String> forgotPassword({required String email}) async {
    final json = await _sendJson(
      'POST',
      '/api/auth/forgot-password',
      payload: {'email': email.trim()},
    );
    return (json['message'] ??
            'If an account with that email exists, a password reset code has been sent.')
        .toString();
  }

  /// `POST /api/auth/reset-password` -> `200 { message }`
  Future<String> resetPassword({
    String? email,
    required String token,
    required String newPassword,
  }) async {
    final json = await _sendJson(
      'POST',
      '/api/auth/reset-password',
      payload: {
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        'token': extractTokenInput(token),
        'newPassword': newPassword,
      },
    );
    return (json['message'] ?? 'Your password has been reset.').toString();
  }

  /// `GET /api/auth/me` -> `200 { user }`
  Future<AuthUser> getMe({required String accessToken}) async {
    final body = await _sendJson(
      'GET',
      '/api/auth/me',
      accessToken: accessToken,
    );
    final rawUser = body['user'];
    if (rawUser is! Map<String, dynamic>) {
      throw const AuthApiException(message: 'Unexpected server response.');
    }
    return AuthUser.fromJson(rawUser);
  }

  /// `PATCH /api/auth/consent` -> `200 { user }`
  Future<AuthUser> acceptConsent({required String accessToken}) async {
    final body = await _sendJson(
      'PATCH',
      '/api/auth/consent',
      accessToken: accessToken,
      payload: const {},
    );
    final rawUser = body['user'];
    if (rawUser is! Map<String, dynamic>) {
      throw const AuthApiException(message: 'Unexpected server response.');
    }
    return AuthUser.fromJson(rawUser);
  }

  /// `GET /api/app/bootstrap` -> `200 { user, profiles, historyByProfile }`
  Future<AppBootstrapData> bootstrapApp({required String accessToken}) async {
    final body = await _sendJson(
      'GET',
      '/api/app/bootstrap',
      accessToken: accessToken,
    );
    final rawUser = body['user'];
    if (rawUser is! Map<String, dynamic>) {
      throw const AuthApiException(message: 'Unexpected bootstrap payload.');
    }
    final user = AuthUser.fromJson(rawUser);
    final rawProfiles = body['profiles'] as List? ?? const [];
    final profiles = <Profile>[
      for (final item in rawProfiles)
        if (item is Map) Profile.fromJson(Map<String, dynamic>.from(item)),
    ];
    final rawHistories = body['historyByProfile'] as Map? ?? const {};
    final histories = <String, History>{};
    for (final entry in rawHistories.entries) {
      if (entry.value is Map) {
        histories[entry.key.toString()] = _decodeHistory(
          Map<String, dynamic>.from(entry.value as Map),
        );
      }
    }
    return AppBootstrapData(
      user: user,
      profiles: profiles,
      historyByProfile: histories,
    );
  }

  /// `POST /api/profiles` -> `201 { profile }`
  Future<Profile> createOrUpsertProfile({
    required String accessToken,
    required Profile profile,
  }) async {
    final body = await _sendJson(
      'POST',
      '/api/profiles',
      accessToken: accessToken,
      payload: profile.toJson(),
    );
    final raw = body['profile'];
    if (raw is Map<String, dynamic>) return Profile.fromJson(raw);
    return profile;
  }

  /// `PATCH /api/profiles/:id` -> `200 { profile }`
  Future<Profile> updateProfile({
    required String accessToken,
    required Profile profile,
  }) async {
    final body = await _sendJson(
      'PATCH',
      '/api/profiles/${Uri.encodeComponent(profile.id)}',
      accessToken: accessToken,
      payload: profile.toJson(),
    );
    final raw = body['profile'];
    if (raw is Map<String, dynamic>) return Profile.fromJson(raw);
    return profile;
  }

  /// `DELETE /api/profiles/:id`
  Future<void> deleteProfile({
    required String accessToken,
    required String profileId,
  }) async {
    await _sendJson(
      'DELETE',
      '/api/profiles/${Uri.encodeComponent(profileId)}',
      accessToken: accessToken,
    );
  }

  /// `PUT /api/profiles/:id/assessment` -> `200 { profile }`
  Future<Profile?> saveAssessmentProgress({
    required String accessToken,
    required String profileId,
    required Map<String, dynamic> payload,
  }) async {
    final body = await _sendJson(
      'PUT',
      '/api/profiles/${Uri.encodeComponent(profileId)}/assessment',
      accessToken: accessToken,
      payload: payload,
    );
    final raw = body['profile'];
    if (raw is Map<String, dynamic>) return Profile.fromJson(raw);
    return null;
  }

  /// `POST /api/profiles/:id/history/events`
  Future<void> recordHistoryEvent({
    required String accessToken,
    required String profileId,
    required String type,
    required Map<String, dynamic> data,
  }) async {
    await _sendJson(
      'POST',
      '/api/profiles/${Uri.encodeComponent(profileId)}/history/events',
      accessToken: accessToken,
      payload: {'type': type, 'data': data},
    );
  }

  /// `DELETE /api/profiles/:id/history`
  Future<void> clearProfileHistory({
    required String accessToken,
    required String profileId,
  }) async {
    await _sendJson(
      'DELETE',
      '/api/profiles/${Uri.encodeComponent(profileId)}/history',
      accessToken: accessToken,
    );
  }

  History _decodeHistory(Map<String, dynamic> json) {
    final attempts = <Attempt>[];
    for (final a in (json['attempts'] as List? ?? const [])) {
      try {
        attempts.add(Attempt.fromJson(Map<String, dynamic>.from(a as Map)));
      } catch (_) {}
    }
    final checks = <CheckRecord>[];
    for (final c in (json['checks'] as List? ?? const [])) {
      try {
        checks.add(CheckRecord.fromJson(Map<String, dynamic>.from(c as Map)));
      } catch (_) {}
    }
    final challenges = <ChallengeRecord>[];
    for (final c in (json['challenges'] as List? ?? const [])) {
      try {
        challenges.add(
          ChallengeRecord.fromJson(Map<String, dynamic>.from(c as Map)),
        );
      } catch (_) {}
    }
    final games = <FingerGameRecord>[];
    for (final g in (json['games'] as List? ?? const [])) {
      try {
        games.add(
          FingerGameRecord.fromJson(Map<String, dynamic>.from(g as Map)),
        );
      } catch (_) {}
    }
    return History(
      attempts: attempts,
      checks: checks,
      challenges: challenges,
      games: games,
    );
  }

  Future<Map<String, dynamic>> _sendJson(
    String method,
    String path, {
    String? accessToken,
    Map<String, dynamic>? payload,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (payload != null) {
      headers['Content-Type'] = 'application/json';
    }
    if (accessToken != null && accessToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $accessToken';
    }

    final uri = _uri(path);
    final http.Response res;
    try {
      final encoded = payload == null ? null : jsonEncode(payload);
      res = await switch (method) {
        'GET' => _client.get(uri, headers: headers),
        'PATCH' => _client.patch(uri, headers: headers, body: encoded),
        'PUT' => _client.put(uri, headers: headers, body: encoded),
        'DELETE' => _client.delete(uri, headers: headers),
        _ => _client.post(uri, headers: headers, body: encoded),
      }.timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const AuthApiException(
        message: 'Connection timed out while contacting the server.',
        isNetworkError: true,
      );
    } catch (e) {
      throw AuthApiException(
        message: 'Could not reach the server: $e',
        isNetworkError: true,
      );
    }
    return _handleResponse(res);
  }

  Map<String, dynamic> _handleResponse(http.Response res) {
    final decoded = _tryDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return decoded ?? <String, dynamic>{};
    }

    final serverMsg = decoded?['message']?.toString().trim();
    final serverCode = decoded?['code']?.toString().trim();
    final fallback = res.statusCode == 429
        ? (res.body.trim().isNotEmpty
              ? res.body.trim()
              : 'Too many requests, please try again later.')
        : 'Request failed (${res.statusCode}).';

    throw AuthApiException(
      message: (serverMsg != null && serverMsg.isNotEmpty)
          ? serverMsg
          : fallback,
      statusCode: res.statusCode,
      code: serverCode,
    );
  }

  AuthSessionData _parseSession(Map<String, dynamic> json) {
    final token = json['accessToken']?.toString() ?? '';
    final rawUser = json['user'];
    if (token.isEmpty || rawUser is! Map<String, dynamic>) {
      throw const AuthApiException(message: 'Invalid authentication response.');
    }
    return AuthSessionData(
      accessToken: token,
      user: AuthUser.fromJson(rawUser),
    );
  }

  Map<String, dynamic>? _tryDecode(String raw) {
    if (raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  void dispose() => _client.close();
}
