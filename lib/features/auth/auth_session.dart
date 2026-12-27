import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/app_data.dart';
import 'auth_api.dart';

/// Configurable base URL for the Khatty backend API.
class ApiBaseUrlNotifier extends Notifier<String> {
  @override
  String build() => AuthApiClient.defaultBaseUrl;

  void setUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isNotEmpty) {
      state = trimmed.endsWith('/')
          ? trimmed.substring(0, trimmed.length - 1)
          : trimmed;
    }
  }
}

final apiBaseUrlProvider = NotifierProvider<ApiBaseUrlNotifier, String>(
  ApiBaseUrlNotifier.new,
);

/// Shared [AuthApiClient] bound to [apiBaseUrlProvider].
final authApiProvider = Provider<AuthApiClient>((ref) {
  final baseUrl = ref.watch(apiBaseUrlProvider);
  final client = AuthApiClient(baseUrl: baseUrl);
  ref.onDispose(client.dispose);
  return client;
});

/// Current authenticated backend session (`accessToken` + `user`).
class AuthSessionState {
  const AuthSessionState({this.user, this.accessToken});

  final AuthUser? user;
  final String? accessToken;

  bool get isAuthenticated => user != null && accessToken != null;
}

class AuthSessionNotifier extends Notifier<AuthSessionState> {
  @override
  AuthSessionState build() => const AuthSessionState();

  AuthApiClient get _api => ref.read(authApiProvider);

  Future<AuthSessionData> login({
    required String email,
    required String password,
  }) async {
    final session = await _api.login(email: email, password: password);
    state = AuthSessionState(
      user: session.user,
      accessToken: session.accessToken,
    );
    await _hydrateAppData(session.accessToken);
    return session;
  }

  Future<void> _hydrateAppData(String accessToken) async {
    try {
      final boot = await _api.bootstrapApp(accessToken: accessToken);
      state = AuthSessionState(user: boot.user, accessToken: accessToken);
      await ref.read(appDataProvider.notifier).syncFromBootstrap(boot);
    } catch (e) {
      debugPrint('Bootstrap sync skipped/failed: $e');
    }
  }

  Future<String> register({
    required String username,
    required String email,
    required String password,
  }) => _api.register(username: username, email: email, password: password);

  Future<String> verifyEmail({String? email, required String token}) =>
      _api.verifyEmail(email: email, token: token);

  Future<String> resendVerification({required String email}) =>
      _api.resendVerification(email: email);

  Future<String> forgotPassword({required String email}) =>
      _api.forgotPassword(email: email);

  Future<String> resetPassword({
    String? email,
    required String token,
    required String newPassword,
  }) =>
      _api.resetPassword(email: email, token: token, newPassword: newPassword);

  Future<void> acceptConsent() async {
    final token = state.accessToken;
    if (token == null) return;
    try {
      final user = await _api.acceptConsent(accessToken: token);
      state = AuthSessionState(user: user, accessToken: token);
    } catch (e) {
      debugPrint('Consent sync failed: $e');
      if (state.user != null) {
        state = AuthSessionState(
          user: state.user!.copyWith(consentAccepted: true),
          accessToken: token,
        );
      }
    }
  }

  Future<AuthSessionData?> tryRefresh() async {
    try {
      final session = await _api.refreshToken();
      state = AuthSessionState(
        user: session.user,
        accessToken: session.accessToken,
      );
      await _hydrateAppData(session.accessToken);
      return session;
    } catch (_) {
      state = const AuthSessionState();
      return null;
    }
  }

  Future<AuthUser?> fetchCurrentUser() async {
    final token = state.accessToken;
    if (token == null) return null;
    try {
      final user = await _api.getMe(accessToken: token);
      state = AuthSessionState(user: user, accessToken: token);
      return user;
    } on AuthApiException catch (e) {
      if (e.statusCode == 401) {
        final refreshed = await tryRefresh();
        return refreshed?.user;
      }
      rethrow;
    }
  }

  Future<void> logout() async {
    try {
      await _api.logout();
    } catch (_) {
      // Clear local session even if the backend is offline.
    } finally {
      state = const AuthSessionState();
      await ref.read(appDataProvider.notifier).clearAllSessionData();
    }
  }
}

final authSessionProvider =
    NotifierProvider<AuthSessionNotifier, AuthSessionState>(
      AuthSessionNotifier.new,
    );
