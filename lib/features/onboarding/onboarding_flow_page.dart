import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/l10n.dart';
import '../../core/models/assessment_state.dart';
import '../../core/models/profile.dart';
import '../../core/state/app_data.dart';
import '../../core/theme/khatty_theme.dart';
import '../../core/widgets/khatty_components.dart';
import '../../core/widgets/khatty_mascot.dart';
import '../assessment/assessment_report_page.dart';
import '../assessment/assessment_review_page.dart';
import '../assessment/initial_assessment_page.dart';
import '../auth/auth_page.dart';
import '../auth/auth_session.dart';
import '../profiles/profile_form_page.dart';
import 'consent_page.dart';
import 'hand_over_page.dart';

enum _OnboardingStage {
  welcome,
  auth,
  consent,
  profile,
  assessment,
  review,
  handOver,
}

/// Complete first-run (and "Add child" from Settings) flow.
class OnboardingFlowPage extends ConsumerStatefulWidget {
  const OnboardingFlowPage({super.key, this.startAtChildSetup = false});

  /// When true (adding another child while already signed in), jumps straight
  /// to child profile setup without repeating welcome slides or login.
  final bool startAtChildSetup;

  @override
  ConsumerState<OnboardingFlowPage> createState() => _OnboardingFlowPageState();
}

class _OnboardingFlowPageState extends ConsumerState<OnboardingFlowPage> {
  late _OnboardingStage _stage = widget.startAtChildSetup
      ? _OnboardingStage.profile
      : _OnboardingStage.welcome;
  var _slide = 0;
  var _authTab = AuthTab.register;
  var _assessmentCompleted = false;
  Profile? _draftProfile;

  static List<_SlideData> _slidesFor(L10n l) => [
    _SlideData(
      background: KhattyColors.pastelPeach,
      title: l.t('Welcome to Khatty!', 'أهلاً بك في خطي!'),
      body: l.t(
        'A playful handwriting adventure with Qalloum guiding every stroke '
            'and celebrating every try.',
        'مغامرة ممتعة لتعلّم الخط مع قلّوم الذي يرشدك في كل خطوة ويحتفل بكل محاولة.',
      ),
      kind: _SlideKind.welcome,
    ),
    _SlideData(
      background: KhattyColors.pastelSky,
      title: l.t('Write, play, and collect stars', 'اكتب والعب واجمع النجوم'),
      body: l.t(
        'Short, encouraging activities where every attempt builds skill — '
            'never harsh red marks or stressful scores.',
        'أنشطة قصيرة ومشجّعة تبني المهارة في كل محاولة، بلا علامات حمراء أو توتر.',
      ),
      kind: _SlideKind.play,
    ),
    _SlideData(
      background: KhattyColors.pastelLavender,
      title: l.t('Calm insights for parents', 'متابعة هادئة لولي الأمر'),
      body: l.t(
        'Clear handwriting indicators and exportable summaries in Parent '
            'Mode, while children simply enjoy playing.',
        'مؤشرات واضحة وتقارير جاهزة للمشاركة في وضع ولي الأمر، بينما يستمتع الطفل باللعب.',
      ),
      kind: _SlideKind.insights,
    ),
  ];

  void _nextSlide() {
    if (_slide < 2) {
      setState(() => _slide++);
    } else {
      setState(() {
        _authTab = AuthTab.register;
        _stage = _OnboardingStage.auth;
      });
    }
  }

  void _prevSlide() {
    if (_slide > 0) setState(() => _slide--);
  }

  void _handlePostAuth() {
    final auth = ref.read(authSessionProvider);
    final profiles = ref.read(appDataProvider).value?.profiles ?? const [];
    if (profiles.isNotEmpty) {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
      return;
    }
    setState(() {
      _stage = (auth.user?.consentAccepted ?? false)
          ? _OnboardingStage.profile
          : _OnboardingStage.consent;
    });
  }

  Future<void> _finish() async {
    final profile = _draftProfile;
    if (profile == null) return;
    final navigator = Navigator.of(context);
    final exists =
        ref
            .read(appDataProvider)
            .value
            ?.profiles
            .any((p) => p.id == profile.id) ??
        false;
    if (exists) {
      await ref
          .read(appDataProvider.notifier)
          .saveAssessmentProgress(profile.id, onboardingCompleted: true);
    } else {
      await ref
          .read(appDataProvider.notifier)
          .addProfile(
            profile.copyWith(
              assessment: profile.assessment.copyWith(
                onboardingCompleted: true,
              ),
            ),
          );
    }
    if (mounted && navigator.canPop()) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return switch (_stage) {
      _OnboardingStage.welcome => _buildWelcome(context),
      _OnboardingStage.auth => AuthPage(
        initialTab: _authTab,
        onBack: () => setState(() => _stage = _OnboardingStage.welcome),
        onLogin: _handlePostAuth,
        onRegister: _handlePostAuth,
      ),
      _OnboardingStage.consent => ConsentPage(
        onAgree: () async {
          await ref.read(authSessionProvider.notifier).acceptConsent();
          if (mounted) setState(() => _stage = _OnboardingStage.profile);
        },
        onBack: () => setState(() {
          _authTab = AuthTab.register;
          _stage = _OnboardingStage.auth;
        }),
      ),
      _OnboardingStage.profile => ProfileFormPage(
        firstRun: true,
        initialDraft: _draftProfile,
        onDraftReady: (profile) async {
          final created = profile.copyWith(
            assessment: ChildAssessmentState.emptyInOnboarding,
          );
          await ref.read(appDataProvider.notifier).addProfile(created);
          if (mounted) {
            setState(() {
              _draftProfile = created;
              _stage = _OnboardingStage.assessment;
            });
          }
        },
        onBack: widget.startAtChildSetup
            ? () => Navigator.of(context).maybePop()
            : () => setState(() => _stage = _OnboardingStage.consent),
      ),
      _OnboardingStage.assessment => InitialAssessmentPage(
        profile: _draftProfile!,
        onBack: () => setState(() => _stage = _OnboardingStage.profile),
        onSkip: () => setState(() {
          _assessmentCompleted = false;
          _stage = _OnboardingStage.handOver;
        }),
        onComplete: (completedProfile) => setState(() {
          _draftProfile = completedProfile;
          _assessmentCompleted = true;
          _stage = _OnboardingStage.review;
        }),
      ),
      _OnboardingStage.review => AssessmentReviewPage(
        profile: _draftProfile!,
        onFinished: () {
          if (mounted) setState(() => _stage = _OnboardingStage.handOver);
        },
      ),
      _OnboardingStage.handOver => HandOverPage(
        profile: _draftProfile!,
        onStart: _finish,
        onViewReport: _assessmentCompleted
            ? () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AssessmentReportPage(profile: _draftProfile!),
                ),
              )
            : null,
        onBack: _assessmentCompleted
            ? null
            : () => setState(() => _stage = _OnboardingStage.assessment),
      ),
    };
  }

  Widget _buildWelcome(BuildContext context) {
    final l = context.l10n;
    final slides = _slidesFor(l);
    final slide = slides[_slide];
    final text = Theme.of(context).textTheme;
    final isLast = _slide == slides.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                Row(
                  children: [
                    if (_slide > 0)
                      TextButton(
                        key: const Key('onboarding-back'),
                        onPressed: _prevSlide,
                        child: Text(l.back),
                      )
                    else if (Navigator.of(context).canPop())
                      TextButton(
                        key: const Key('onboarding-cancel'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(l.cancel),
                      )
                    else
                      const LanguageToggleButton(),
                    const Spacer(),
                    if (_slide > 0 || Navigator.of(context).canPop()) ...[
                      const LanguageToggleButton(),
                      const SizedBox(width: 4),
                    ],
                    TextButton(
                      key: const Key('onboarding-skip'),
                      onPressed: () => setState(() {
                        _authTab = AuthTab.login;
                        _stage = _OnboardingStage.auth;
                      }),
                      child: Text(l.skip),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                AnimatedSwitcher(
                  duration: KhattyMotion.normal,
                  child: KhattyPastelCard(
                    key: ValueKey(_slide),
                    background: slide.background,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 28,
                    ),
                    child: SizedBox(
                      height: 210,
                      child: _SlideArt(kind: slide.kind),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  slide.title,
                  key: const Key('onboarding-title'),
                  textAlign: TextAlign.center,
                  style: text.headlineMedium?.copyWith(
                    color: KhattyColors.childInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  slide.body,
                  textAlign: TextAlign.center,
                  style: text.bodyLarge?.copyWith(
                    color: KhattyColors.textMuted,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < slides.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      AnimatedContainer(
                        duration: KhattyMotion.fast,
                        width: i == _slide ? 26 : 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: i == _slide
                              ? KhattyColors.primary
                              : KhattyColors.surfaceBorder,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 24),
                FilledButton(
                  key: const Key('onboarding-next'),
                  onPressed: _nextSlide,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                  child: Text(isLast ? l.t('Get started', 'هيا نبدأ') : l.next),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l.t('Already have an account? ', 'لديك حساب؟ '),
                        style: text.bodyMedium?.copyWith(
                          color: KhattyColors.textMuted,
                        ),
                      ),
                      TextButton(
                        key: const Key('onboarding-login'),
                        onPressed: () => setState(() {
                          _authTab = AuthTab.login;
                          _stage = _OnboardingStage.auth;
                        }),
                        child: Text(l.t('Log in', 'تسجيل الدخول')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _SlideKind { welcome, play, insights }

class _SlideData {
  const _SlideData({
    required this.background,
    required this.title,
    required this.body,
    required this.kind,
  });

  final Color background;
  final String title;
  final String body;
  final _SlideKind kind;
}

class _SlideArt extends StatelessWidget {
  const _SlideArt({required this.kind});

  final _SlideKind kind;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return switch (kind) {
      _SlideKind.welcome => const Center(
        child: QalloumMascot(pose: QalloumPose.wave, height: 170),
      ),
      _SlideKind.play => Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 4,
            child: SizedBox(
              width: 170,
              height: 96,
              child: SvgPicture.asset(
                'assets/illustrations/game_river_bridge.svg',
                fit: BoxFit.contain,
              ),
            ),
          ),
          const Positioned(
            bottom: 0,
            child: QalloumMascot(pose: QalloumPose.celebrate, height: 126),
          ),
        ],
      ),
      _SlideKind.insights => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const QalloumMascot(pose: QalloumPose.idle, height: 132),
          const SizedBox(width: 14),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: KhattyColors.parentNavy,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_graph_rounded,
                        color: KhattyColors.star,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          l.t('Great progress!', 'تقدّم رائع!'),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                KhattyPillBadge(
                  label: l.t(
                    'Saved safely to your account',
                    'بياناتك محفوظة بأمان في حسابك',
                  ),
                  icon: Icons.verified_user_outlined,
                  background: KhattyColors.surfaceCard,
                  foreground: KhattyColors.success,
                ),
              ],
            ),
          ),
        ],
      ),
    };
  }
}
