import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/i18n/l10n.dart';
import '../../core/models/assessment_state.dart';
import '../../core/models/profile.dart';
import '../../core/state/app_data.dart';
import '../../core/theme/khatty_theme.dart';
import '../../core/widgets/khatty_components.dart';
import 'assessment_models.dart';
import 'assessment_writing_page.dart';
import 'basic_info_page.dart';
import 'questionnaire_page.dart';

/// Initial Assessment Hub (`التقييم الأولي`) with 4 sequential steps persisted
/// in MongoDB so parents resume from their exact saved progress on re-login.
class InitialAssessmentPage extends ConsumerStatefulWidget {
  const InitialAssessmentPage({
    super.key,
    required this.profile,
    this.onComplete,
    this.onSkip,
    this.onBack,
  });

  final Profile profile;
  final ValueChanged<Profile>? onComplete;
  final VoidCallback? onSkip;
  final VoidCallback? onBack;

  @override
  ConsumerState<InitialAssessmentPage> createState() =>
      _InitialAssessmentPageState();
}

class _InitialAssessmentPageState extends ConsumerState<InitialAssessmentPage> {
  late Profile _workingProfile = widget.profile;
  bool _submitting = false;

  @override
  void didUpdateWidget(covariant InitialAssessmentPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.id != widget.profile.id ||
        oldWidget.profile.assessment.completedSteps !=
            widget.profile.assessment.completedSteps) {
      _workingProfile = widget.profile;
    }
  }

  Profile get _liveProfile {
    final profiles = ref.read(appDataProvider).value?.profiles ?? const [];
    for (final p in profiles) {
      if (p.id == _workingProfile.id) return p;
    }
    return _workingProfile;
  }

  Future<void> _persistStep({
    int? completedSteps,
    String? name,
    Hand? hand,
    ChildBasicInfo? basicInfo,
    AssessmentQuestionnaireState? medical,
    AssessmentQuestionnaireState? general,
    AssessmentWritingState? writing,
    bool submit = false,
  }) async {
    final existsInStore =
        ref
            .read(appDataProvider)
            .value
            ?.profiles
            .any((p) => p.id == _workingProfile.id) ??
        false;

    if (existsInStore) {
      final updated = await ref
          .read(appDataProvider.notifier)
          .saveAssessmentProgress(
            _workingProfile.id,
            completedSteps: completedSteps,
            name: name,
            hand: hand,
            basicInfo: basicInfo,
            medical: medical,
            general: general,
            writing: writing,
            submit: submit,
          );
      if (mounted) setState(() => _workingProfile = updated);
    } else {
      final curr = _workingProfile.assessment;
      final updated = _workingProfile.copyWith(
        name: name ?? _workingProfile.name,
        hand: hand ?? _workingProfile.hand,
        basicInfo: basicInfo ?? _workingProfile.basicInfo,
        assessment: curr.copyWith(
          completedSteps: completedSteps != null
              ? (completedSteps > curr.completedSteps
                    ? completedSteps
                    : curr.completedSteps)
              : curr.completedSteps,
          medical: medical ?? curr.medical,
          general: general ?? curr.general,
          writing: writing ?? curr.writing,
          submittedAt: submit ? () => DateTime.now().toUtc() : null,
          report: submit
              ? () => ChildAssessmentReport.compute(
                  medicalAnswers: (medical ?? curr.medical).answers,
                  generalAnswers: (general ?? curr.general).answers,
                  writingTasks: (writing ?? curr.writing).tasks,
                )
              : null,
        ),
      );
      if (mounted) setState(() => _workingProfile = updated);
    }
  }

  Future<void> _openStep(int index, L10n l) async {
    final profile = _liveProfile;
    final completedCount = profile.assessment.completedSteps;
    if (index > completedCount) {
      final prevTitles = [
        l.t('Basic information', 'المعلومات الأساسية'),
        l.t('Medical information', 'المعلومات الطبية'),
        l.t('General questions', 'أسئلة عامة'),
      ];
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              l.t(
                'Complete "${prevTitles[index - 1]}" first to unlock this step.',
                'أكمل خطوة "${prevTitles[index - 1]}" أولاً لفتح هذه الخطوة.',
              ),
            ),
          ),
        );
      return;
    }

    switch (index) {
      case 0:
        final res = await Navigator.of(context).push<BasicInfoResult>(
          MaterialPageRoute<BasicInfoResult>(
            builder: (_) => BasicInfoPage(profile: profile),
          ),
        );
        if (res != null) {
          await _persistStep(
            completedSteps: 1,
            name: res.name,
            hand: res.hand,
            basicInfo: res.basicInfo,
          );
        }
      case 1:
        final res = await Navigator.of(context)
            .push<AssessmentQuestionnaireState>(
              MaterialPageRoute<AssessmentQuestionnaireState>(
                builder: (_) => QuestionnairePage(
                  title: l.t('Medical information', 'المعلومات الطبية'),
                  questions: AssessmentQuestionBank.medicalQuestions,
                  initialState: profile.assessment.medical,
                  onProgressSaved: (state) => _persistStep(medical: state),
                  accentColor: KhattyColors.primaryDark,
                  softAccentColor: KhattyColors.pastelSky,
                ),
              ),
            );
        if (res != null && res.completed) {
          await _persistStep(completedSteps: 2, medical: res);
        }
      case 2:
        final res = await Navigator.of(context)
            .push<AssessmentQuestionnaireState>(
              MaterialPageRoute<AssessmentQuestionnaireState>(
                builder: (_) => QuestionnairePage(
                  title: l.t('General questions', 'أسئلة عامة'),
                  questions: AssessmentQuestionBank.generalQuestions,
                  initialState: profile.assessment.general,
                  onProgressSaved: (state) => _persistStep(general: state),
                  accentColor: KhattyColors.pastelLavenderStrong,
                  softAccentColor: KhattyColors.pastelLavender,
                ),
              ),
            );
        if (res != null && res.completed) {
          await _persistStep(completedSteps: 3, general: res);
        }
      case 3:
        final res = await Navigator.of(context).push<AssessmentWritingState>(
          MaterialPageRoute<AssessmentWritingState>(
            builder: (_) => AssessmentWritingPage(
              initialState: profile.assessment.writing,
              onProgressSaved: (state) => _persistStep(writing: state),
            ),
          ),
        );
        if (res != null && res.completed) {
          await _persistStep(completedSteps: 4, writing: res);
        }
    }
  }

  Future<void> _finish(L10n l) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await _persistStep(completedSteps: 4, submit: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
    if (!mounted) return;

    final finalProfile = _liveProfile;
    if (widget.onComplete != null) {
      widget.onComplete!(finalProfile);
      return;
    }

    // Opened from inside Parent Mode (Settings or Results): return directly
    // instead of showing the first-time HandOver screen.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            l.t(
              'Assessment saved. Your report is ready.',
              'تم حفظ التقييم وإعداد التقرير بنجاح.',
            ),
          ),
        ),
      );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;
    // Watch appDataProvider so step completion state stays live.
    ref.watch(appDataProvider);
    final profile = _liveProfile;
    final completedCount = profile.assessment.completedSteps;

    final steps = [
      _StepSpec(
        title: l.t('Basic information', 'المعلومات الأساسية'),
        subtitle: l.t(
          'Personal details & writing hand preference',
          'البيانات الشخصية للطفل وتفضيل اليد',
        ),
        icon: Icons.description_outlined,
        accent: KhattyColors.primary,
        softBg: KhattyColors.primarySoft,
      ),
      _StepSpec(
        title: l.t('Medical information', 'المعلومات الطبية'),
        subtitle: l.t(
          'Vision, hearing & developmental history (7 questions)',
          'تاريخ النظر والسمع والتطور الحركي (٧ أسئلة)',
        ),
        icon: Icons.medical_information_outlined,
        accent: KhattyColors.childInk,
        softBg: KhattyColors.pastelSky,
      ),
      _StepSpec(
        title: l.t('General questions', 'أسئلة عامة'),
        subtitle: l.t(
          'Writing habits & classroom observations (14 questions)',
          'عادات الكتابة والملاحظات اليومية (١٤ سؤالاً)',
        ),
        icon: Icons.quiz_outlined,
        accent: KhattyColors.pastelLavenderStrong,
        softBg: KhattyColors.pastelLavender,
      ),
      _StepSpec(
        title: l.t('Writing exercise', 'تمارين الكتابة'),
        subtitle: l.t(
          'Short guided tracing activities with Qalloum',
          'أنشطة تتبّع قصيرة مع قلّوم',
        ),
        icon: Icons.edit_note_rounded,
        accent: KhattyColors.success,
        softBg: KhattyColors.successSoft,
      ),
    ];

    final allDone = completedCount >= steps.length;
    final progress = completedCount / steps.length;

    return Scaffold(
      body: Column(
        children: [
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [KhattyColors.primary, KhattyColors.primaryDark],
              ),
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(KhattyRadii.childCard),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed:
                                  widget.onBack ??
                                  () => Navigator.of(context).maybePop(),
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.white.withValues(
                                  alpha: 0.2,
                                ),
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.arrow_back_rounded),
                              tooltip: l.back,
                            ),
                            Expanded(
                              child: Text(
                                l.t('Initial assessment', 'التقييم الأولي'),
                                textAlign: TextAlign.center,
                                style: text.titleLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (widget.onSkip != null)
                              TextButton(
                                key: const Key('assessment-skip'),
                                onPressed: widget.onSkip,
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                ),
                                child: Text(l.skip),
                              )
                            else
                              const SizedBox(width: 48),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l.t(
                            'Help us understand ${profile.name}\'s needs better',
                            'ساعدنا نفهم احتياجات ${profile.name} بشكل أفضل',
                          ),
                          textAlign: TextAlign.center,
                          style: text.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 8,
                                  backgroundColor: Colors.white.withValues(
                                    alpha: 0.25,
                                  ),
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                        KhattyColors.star,
                                      ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              l.t(
                                '$completedCount of ${steps.length}',
                                '$completedCount من ${steps.length}',
                              ),
                              style: text.labelLarge?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  itemCount: steps.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => _StepCard(
                    key: Key('assessment-step-$i'),
                    spec: steps[i],
                    completed: i < completedCount,
                    locked: i > completedCount,
                    onTap: () => _openStep(i, l),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: FilledButton(
                    key: const Key('assessment-finish'),
                    onPressed: (allDone && !_submitting)
                        ? () => _finish(l)
                        : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                    ),
                    child: _submitting
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Text(l.t('Finish', 'إنهاء')),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepSpec {
  const _StepSpec({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.softBg,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final Color softBg;
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    super.key,
    required this.spec,
    required this.completed,
    required this.locked,
    required this.onTap,
  });

  final _StepSpec spec;
  final bool completed;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final borderColor = completed
        ? KhattyColors.success
        : (locked
              ? KhattyColors.surfaceBorder
              : spec.accent.withValues(alpha: 0.65));

    return KhattyPastelCard(
      background: locked ? KhattyColors.surfaceApp : KhattyColors.surfaceCard,
      borderColor: borderColor,
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Opacity(
            opacity: locked ? 0.55 : 1,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: spec.softBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(spec.icon, color: spec.accent, size: 26),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  spec.title,
                  style: text.titleSmall?.copyWith(
                    color: locked
                        ? KhattyColors.textMuted
                        : KhattyColors.childInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  spec.subtitle,
                  style: text.bodySmall?.copyWith(
                    color: KhattyColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (completed)
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: KhattyColors.successSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 20,
                color: KhattyColors.success,
              ),
            )
          else if (locked)
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: KhattyColors.amberSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.lock_outline_rounded,
                size: 18,
                color: KhattyColors.amber,
              ),
            )
          else
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: spec.softBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: spec.accent,
              ),
            ),
        ],
      ),
    );
  }
}
