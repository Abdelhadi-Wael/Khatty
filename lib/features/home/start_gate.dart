import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/assessment_state.dart';
import '../../core/models/profile.dart';
import '../../core/state/app_data.dart';
import '../assessment/assessment_report_page.dart';
import '../assessment/assessment_review_page.dart';
import '../assessment/initial_assessment_page.dart';
import '../auth/auth_session.dart';
import '../onboarding/consent_page.dart';
import '../onboarding/hand_over_page.dart';
import '../onboarding/onboarding_flow_page.dart';
import '../onboarding/splash_page.dart';
import '../profiles/profile_form_page.dart';
import '../profiles/profile_picker_page.dart';
import 'main_shell.dart';

/// Decides the active top-level screen from persisted MongoDB/session state:
/// - Unauthenticated & no local profiles -> [OnboardingFlowPage]
/// - Authenticated with no consent yet -> [ConsentPage]
/// - Authenticated with consent & no child profile yet -> [ProfileFormPage]
/// - Child profile with unfinished onboarding/assessment -> resumes right where
///   they left off inside [InitialAssessmentPage] -> [AssessmentReviewPage] -> [HandOverPage]
/// - Completed -> [MainShell] or [ProfilePickerPage]
class StartGate extends ConsumerStatefulWidget {
  const StartGate({
    super.key,
    this.splashDuration = const Duration(milliseconds: 1200),
  });

  final Duration splashDuration;

  @override
  ConsumerState<StartGate> createState() => _StartGateState();
}

class _StartGateState extends ConsumerState<StartGate> {
  Timer? _timer;
  late var _splashDone = widget.splashDuration == Duration.zero;
  bool _sessionChecked = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(authSessionProvider.notifier).tryRefresh();
      if (mounted) setState(() => _sessionChecked = true);
    });
    if (!_splashDone) {
      _timer = Timer(widget.splashDuration, () {
        if (mounted) setState(() => _splashDone = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(appDataProvider);
    final auth = ref.watch(authSessionProvider);
    if (!_splashDone || !_sessionChecked) return const SplashPage();

    return data.when(
      loading: () => const SplashPage(),
      error: (e, _) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Couldn't load your saved data."),
              const SizedBox(height: 8),
              Text('$e', style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => ref.invalidate(appDataProvider),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
      data: (d) {
        if (d.profiles.isEmpty) {
          if (!auth.isAuthenticated) {
            return const OnboardingFlowPage();
          }
          if (!(auth.user?.consentAccepted ?? false)) {
            return ConsentPage(
              onAgree: () =>
                  ref.read(authSessionProvider.notifier).acceptConsent(),
              onBack: () => ref.read(authSessionProvider.notifier).logout(),
            );
          }
          return ProfileFormPage(
            firstRun: true,
            onDraftReady: (draft) async {
              await ref
                  .read(appDataProvider.notifier)
                  .addProfile(
                    draft.copyWith(
                      assessment: ChildAssessmentState.emptyInOnboarding,
                    ),
                  );
            },
            onBack: () => ref.read(authSessionProvider.notifier).logout(),
          );
        }

        Profile? pendingProfile;
        for (final p in d.profiles) {
          if (!p.assessment.onboardingCompleted) {
            pendingProfile = p;
            break;
          }
        }
        if (pendingProfile != null) {
          return _ResumeAssessmentFlow(
            key: ValueKey('resume-${pendingProfile.id}'),
            profile: pendingProfile,
          );
        }

        return d.current == null
            ? ProfilePickerPage(profiles: d.profiles)
            : const MainShell();
      },
    );
  }
}

enum _ResumeStage { assessment, review, handOver }

class _ResumeAssessmentFlow extends ConsumerStatefulWidget {
  const _ResumeAssessmentFlow({super.key, required this.profile});

  final Profile profile;

  @override
  ConsumerState<_ResumeAssessmentFlow> createState() =>
      _ResumeAssessmentFlowState();
}

class _ResumeAssessmentFlowState extends ConsumerState<_ResumeAssessmentFlow> {
  _ResumeStage _stage = _ResumeStage.assessment;
  bool _skipped = false;

  @override
  Widget build(BuildContext context) {
    final profiles = ref.watch(appDataProvider).value?.profiles ?? const [];
    var live = widget.profile;
    for (final p in profiles) {
      if (p.id == widget.profile.id) {
        live = p;
        break;
      }
    }

    return switch (_stage) {
      _ResumeStage.assessment => InitialAssessmentPage(
        profile: live,
        onBack: () => ref.read(appDataProvider.notifier).deleteProfile(live.id),
        onSkip: () => setState(() {
          _skipped = true;
          _stage = _ResumeStage.handOver;
        }),
        onComplete: (_) => setState(() {
          _skipped = false;
          _stage = _ResumeStage.review;
        }),
      ),
      _ResumeStage.review => AssessmentReviewPage(
        profile: live,
        onFinished: () {
          if (mounted) setState(() => _stage = _ResumeStage.handOver);
        },
      ),
      _ResumeStage.handOver => HandOverPage(
        profile: live,
        onStart: () async {
          await ref
              .read(appDataProvider.notifier)
              .saveAssessmentProgress(live.id, onboardingCompleted: true);
        },
        onViewReport: !_skipped
            ? () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AssessmentReportPage(profile: live),
                ),
              )
            : null,
        onBack: _skipped
            ? () => setState(() => _stage = _ResumeStage.assessment)
            : null,
      ),
    };
  }
}
