import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_api.dart';
import '../../features/auth/auth_session.dart';
import '../i18n/app_language.dart';
import '../models/assessment_state.dart';
import '../models/history.dart';
import '../models/profile.dart';
import '../storage/progress_store.dart';

/// Where data is saved locally. Tests override this with a temporary folder.
final progressStoreProvider = Provider<ProgressStore>((ref) => ProgressStore());

/// The profiles on this device, who is practising now, and their history.
class AppData {
  const AppData({
    required this.profiles,
    this.current,
    required this.history,
    this.dev = const DevOptions(),
  });

  final List<Profile> profiles;

  /// Null while nobody is chosen (the profile picker is shown).
  final Profile? current;

  /// History of [current]; empty when nobody is chosen.
  final History history;

  final DevOptions dev;

  AppData copyWith({
    List<Profile>? profiles,
    Profile? Function()? current,
    History? history,
    DevOptions? dev,
  }) => AppData(
    profiles: profiles ?? this.profiles,
    current: current == null ? this.current : current(),
    history: history ?? this.history,
    dev: dev ?? this.dev,
  );
}

/// Loads and changes [AppData]. Changes are cached locally and persisted to
/// MongoDB when the user is signed in.
class AppDataNotifier extends AsyncNotifier<AppData> {
  ProgressStore get _store => ref.read(progressStoreProvider);
  AppData? get _data => state.value;

  String? get _accessToken => ref.read(authSessionProvider).accessToken;
  AuthApiClient get _api => ref.read(authApiProvider);

  @override
  Future<AppData> build() async {
    final profiles = await _store.loadProfiles();
    // One profile: go straight in. Several: let them pick.
    final current = profiles.length == 1 ? profiles.single : null;
    return AppData(
      profiles: profiles,
      current: current,
      history: current == null
          ? History.empty
          : await _store.loadHistory(current.id),
      dev: await _store.loadDevOptions(),
    );
  }

  /// Replaces local cached profiles & histories with authoritative state from
  /// MongoDB after login or session refresh.
  Future<void> syncFromBootstrap(AppBootstrapData boot) async {
    final existingIds = (_data?.profiles ?? const <Profile>[])
        .map((p) => p.id)
        .toList();
    for (final oldId in existingIds) {
      await _store.deleteHistory(oldId);
    }

    await _store.saveProfiles(boot.profiles);
    for (final entry in boot.historyByProfile.entries) {
      await _store.saveHistory(entry.key, entry.value);
    }

    final current = boot.profiles.length == 1 ? boot.profiles.single : null;
    final history = current == null
        ? History.empty
        : (boot.historyByProfile[current.id] ?? History.empty);

    state = AsyncData(
      AppData(
        profiles: boot.profiles,
        current: current,
        history: history,
        dev: _data?.dev ?? await _store.loadDevOptions(),
      ),
    );
  }

  /// Clears user profiles and histories from device cache on logout so a
  /// subsequent login never inherits the previous user's data.
  Future<void> clearAllSessionData() async {
    final profiles = _data?.profiles ?? await _store.loadProfiles();
    for (final p in profiles) {
      await _store.deleteHistory(p.id);
    }
    await _store.saveProfiles(const []);
    state = AsyncData(
      AppData(
        profiles: const [],
        current: null,
        history: History.empty,
        dev: _data?.dev ?? await _store.loadDevOptions(),
      ),
    );
  }

  /// Switches to the profile with [id], or back to the picker with null.
  Future<void> select(String? id) async {
    final data = _data;
    if (data == null) return;
    Profile? profile;
    if (id != null) {
      for (final p in data.profiles) {
        if (p.id == id) {
          profile = p;
          break;
        }
      }
    }
    final history = profile == null
        ? History.empty
        : await _store.loadHistory(profile.id);
    state = AsyncData(data.copyWith(current: () => profile, history: history));
  }

  /// Adds a profile, persists it to MongoDB if signed in, and selects it.
  Future<void> addProfile(Profile p) async {
    final data = _data;
    if (data == null) return;

    var persisted = p;
    final token = _accessToken;
    if (token != null) {
      try {
        persisted = await _api.createOrUpsertProfile(
          accessToken: token,
          profile: p,
        );
      } catch (e) {
        debugPrint('Remote profile save failed: $e');
      }
    }

    final profiles = [
      for (final old in data.profiles)
        if (old.id != persisted.id) old,
      persisted,
    ];
    await _store.saveProfiles(profiles);
    state = AsyncData(
      data.copyWith(
        profiles: profiles,
        current: () => persisted,
        history: History.empty,
      ),
    );
  }

  Future<void> updateProfile(Profile p) async {
    final data = _data;
    if (data == null) return;

    var persisted = p;
    final token = _accessToken;
    if (token != null) {
      try {
        persisted = await _api.updateProfile(accessToken: token, profile: p);
      } catch (e) {
        debugPrint('Remote profile update failed: $e');
      }
    }

    final profiles = [
      for (final old in data.profiles) old.id == persisted.id ? persisted : old,
    ];
    await _store.saveProfiles(profiles);
    state = AsyncData(
      data.copyWith(
        profiles: profiles,
        current: () =>
            data.current?.id == persisted.id ? persisted : data.current,
      ),
    );
  }

  /// Persists incremental or final initial-assessment updates locally and to
  /// MongoDB so parents resume cleanly across sessions.
  Future<Profile> saveAssessmentProgress(
    String profileId, {
    int? completedSteps,
    bool? onboardingCompleted,
    String? name,
    Hand? hand,
    ChildBasicInfo? basicInfo,
    AssessmentQuestionnaireState? medical,
    AssessmentQuestionnaireState? general,
    AssessmentWritingState? writing,
    bool submit = false,
  }) async {
    final data = _data;
    Profile? existing;
    if (data != null) {
      for (final p in data.profiles) {
        if (p.id == profileId) {
          existing = p;
          break;
        }
      }
    }
    if (existing == null) {
      throw StateError('Profile $profileId not found.');
    }

    final nextAssessment = existing.assessment.copyWith(
      completedSteps: completedSteps != null
          ? (completedSteps > existing.assessment.completedSteps
                ? completedSteps
                : existing.assessment.completedSteps)
          : existing.assessment.completedSteps,
      onboardingCompleted:
          onboardingCompleted ?? existing.assessment.onboardingCompleted,
      medical: medical ?? existing.assessment.medical,
      general: general ?? existing.assessment.general,
      writing: writing ?? existing.assessment.writing,
      submittedAt: submit ? () => DateTime.now().toUtc() : null,
      report: submit
          ? () => ChildAssessmentReport.compute(
              medicalAnswers: (medical ?? existing!.assessment.medical).answers,
              generalAnswers: (general ?? existing!.assessment.general).answers,
              writingTasks: (writing ?? existing!.assessment.writing).tasks,
            )
          : null,
    );

    var updated = existing.copyWith(
      name: name ?? existing.name,
      hand: hand ?? existing.hand,
      basicInfo: basicInfo ?? existing.basicInfo,
      assessment: nextAssessment,
    );

    final token = _accessToken;
    if (token != null) {
      try {
        final remote = await _api.saveAssessmentProgress(
          accessToken: token,
          profileId: profileId,
          payload: {
            'name': ?name,
            if (hand != null) 'hand': hand.name,
            'completedSteps': ?completedSteps,
            'onboardingCompleted': ?onboardingCompleted,
            if (basicInfo != null) 'basicInfo': basicInfo.toJson(),
            if (medical != null) 'medical': medical.toJson(),
            if (general != null) 'general': general.toJson(),
            if (writing != null) 'writing': writing.toJson(),
            if (submit) 'submit': true,
          },
        );
        if (remote != null) {
          updated = remote;
        }
      } catch (e) {
        debugPrint('Remote assessment save failed: $e');
      }
    }

    if (_data != null) {
      final profiles = [
        for (final old in _data!.profiles) old.id == updated.id ? updated : old,
      ];
      await _store.saveProfiles(profiles);
      state = AsyncData(
        _data!.copyWith(
          profiles: profiles,
          current: () =>
              _data!.current?.id == updated.id ? updated : _data!.current,
        ),
      );
    }

    return updated;
  }

  /// Deletes a profile and everything it did on this device and MongoDB.
  Future<void> deleteProfile(String id) async {
    final data = _data;
    if (data == null) return;

    final token = _accessToken;
    if (token != null) {
      try {
        await _api.deleteProfile(accessToken: token, profileId: id);
      } catch (e) {
        debugPrint('Remote profile delete failed: $e');
      }
    }

    final profiles = [...data.profiles.where((p) => p.id != id)];
    await _store.saveProfiles(profiles);
    await _store.deleteHistory(id);
    final wasCurrent = data.current?.id == id;
    state = AsyncData(
      data.copyWith(
        profiles: profiles,
        current: () => wasCurrent ? null : data.current,
        history: wasCurrent ? History.empty : data.history,
      ),
    );
  }

  Future<void> setDevOptions(DevOptions o) async {
    final data = _data;
    if (data == null) return;
    await _store.saveDevOptions(o);
    state = AsyncData(data.copyWith(dev: o));
  }

  Future<void> addAttempt(Attempt a) async {
    final data = _data;
    if (data == null) return;
    await _saveHistory(data.history.withAttempt(a));
    await _syncEvent('attempt', a.toJson());
  }

  Future<void> addCheck(CheckRecord c) async {
    final data = _data;
    if (data == null) return;
    await _saveHistory(data.history.withCheck(c));
    await _syncEvent('check', c.toJson());
  }

  Future<void> addChallenge(ChallengeRecord c) async {
    final data = _data;
    if (data == null) return;
    await _saveHistory(data.history.withChallenge(c));
    await _syncEvent('challenge', c.toJson());
  }

  Future<void> addFingerGame(FingerGameRecord g) async {
    final data = _data;
    if (data == null) return;
    await _saveHistory(data.history.withGame(g));
    await _syncEvent('game', g.toJson());
  }

  Future<void> _syncEvent(String type, Map<String, dynamic> eventJson) async {
    final token = _accessToken;
    final profileId = _data?.current?.id;
    if (token == null || profileId == null) return;
    try {
      await _api.recordHistoryEvent(
        accessToken: token,
        profileId: profileId,
        type: type,
        data: eventJson,
      );
    } catch (e) {
      debugPrint('Remote history sync failed: $e');
    }
  }

  /// Clears all practice attempts, challenges, and checks for the current
  /// profile while keeping the profile itself.
  Future<void> clearCurrentHistory() async {
    final data = _data;
    final current = data?.current;
    if (data == null || current == null) return;

    final token = _accessToken;
    if (token != null) {
      try {
        await _api.clearProfileHistory(
          accessToken: token,
          profileId: current.id,
        );
      } catch (e) {
        debugPrint('Remote history clear failed: $e');
      }
    }

    await _store.deleteHistory(current.id);
    state = AsyncData(data.copyWith(history: History.empty));
  }

  Future<void> _saveHistory(History h) async {
    final data = _data;
    final current = data?.current;
    if (data == null || current == null) return; // nobody to save for
    await _store.saveHistory(current.id, h);
    state = AsyncData(data.copyWith(history: h));
  }
}

final appDataProvider = AsyncNotifierProvider<AppDataNotifier, AppData>(
  AppDataNotifier.new,
);

/// Device-level / pre-profile language selection (used on Onboarding, Consent,
/// and Profile Picker before a learner profile is active).
class AppLanguageNotifier extends Notifier<AppLanguage> {
  @override
  AppLanguage build() => AppLanguage.ar;

  void set(AppLanguage language) => state = language;
}

final appLanguageProvider = NotifierProvider<AppLanguageNotifier, AppLanguage>(
  AppLanguageNotifier.new,
);

/// Effective UI & curriculum language: follows the active learner profile when
/// one is selected, otherwise the pre-profile [appLanguageProvider] toggle.
final effectiveLanguageProvider = Provider<AppLanguage>((ref) {
  final profile = ref.watch(appDataProvider).value?.current;
  return profile?.language ?? ref.watch(appLanguageProvider);
});
