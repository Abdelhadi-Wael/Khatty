import 'package:material_ui/material_ui.dart';

import '../../core/i18n/l10n.dart';
import '../../core/models/assessment_state.dart';
import '../../core/models/profile.dart';
import '../../core/theme/khatty_theme.dart';
import '../../core/widgets/khatty_components.dart';
import 'assessment_models.dart';

/// Displays the real screening summary computed from the parent's saved
/// Basic Info, Medical History (7Q), General Questions (14Q), and Writing
/// Exercise samples persisted in MongoDB.
class AssessmentReportPage extends StatelessWidget {
  const AssessmentReportPage({super.key, required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;
    final assessment = profile.assessment;
    final report =
        assessment.report ??
        ChildAssessmentReport.compute(
          medicalAnswers: assessment.medical.answers,
          generalAnswers: assessment.general.answers,
          writingTasks: assessment.writing.tasks,
        );

    final (badgeBg, badgeFg, badgeLabel) = switch (report.screeningLevel) {
      'elevated' => (
        KhattyColors.riskHighSoft,
        KhattyColors.riskHigh,
        l.t('Elevated indicators', 'مؤشرات مرتفعة'),
      ),
      'moderate' => (
        KhattyColors.riskModerateSoft,
        KhattyColors.riskModerate,
        l.t('Moderate indicators', 'مؤشرات متوسطة'),
      ),
      _ => (
        KhattyColors.riskMildSoft,
        KhattyColors.riskMild,
        l.t('Low indicators', 'مؤشرات منخفضة'),
      ),
    };

    final medicalQuestions = AssessmentQuestionBank.medicalQuestions;
    final flaggedItems = <String>[];
    for (final idx in report.flaggedMedicalIndices) {
      if (idx >= 0 && idx < medicalQuestions.length) {
        final q = medicalQuestions[idx];
        final ansIdx = idx < assessment.medical.answers.length
            ? assessment.medical.answers[idx]
            : null;
        final opts = q.options(l);
        final ansLabel = (ansIdx != null && ansIdx >= 0 && ansIdx < opts.length)
            ? opts[ansIdx]
            : l.t('Yes', 'نعم');
        flaggedItems.add('${q.prompt(l)} — $ansLabel');
      }
    }

    final academicLabel = switch (profile.basicInfo.academicPerformance) {
      'excellent' => l.t('Excellent', 'ممتاز'),
      'average' => l.t('Average', 'متوسط'),
      'below_average' => l.t('Below average', 'أقل من المتوسط'),
      _ => l.t('Good', 'جيد'),
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('Initial screening report', 'تقرير الفحص الأولي')),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                KhattyPastelCard(
                  background: KhattyColors.surfaceCard,
                  borderColor: KhattyColors.surfaceBorder,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile.name,
                                  style: text.headlineSmall?.copyWith(
                                    color: KhattyColors.childInk,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l.t(
                                    'Based on saved parent responses and writing exercises',
                                    'مبني على إجابات ولي الأمر وتمارين الكتابة المحفوظة',
                                  ),
                                  style: text.bodySmall?.copyWith(
                                    color: KhattyColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          KhattyPillBadge(
                            label: badgeLabel,
                            background: badgeBg,
                            foreground: badgeFg,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _MetricBox(
                              title: l.t('Medical factors', 'عوامل طبية'),
                              value: '${report.medicalFlagsCount} / 7',
                              bg: KhattyColors.pastelSky,
                              fg: KhattyColors.childInk,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MetricBox(
                              title: l.t('Writing difficulty', 'صعوبة الكتابة'),
                              value: '${report.generalDifficultyPct}%',
                              bg: KhattyColors.pastelLavender,
                              fg: KhattyColors.pastelLavenderStrong,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MetricBox(
                              title: l.t('Tracing tasks', 'تمارين التتبع'),
                              value: '${report.writingTasksCompleted} / 3',
                              bg: KhattyColors.successSoft,
                              fg: KhattyColors.success,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                KhattyPastelCard(
                  background: KhattyColors.surfaceCard,
                  borderColor: KhattyColors.surfaceBorder,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.t('Child profile details', 'بيانات الطفل المسجلة'),
                        style: text.titleSmall?.copyWith(
                          color: KhattyColors.childInk,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _DetailRow(
                        label: l.writingHand,
                        value: profile.hand == Hand.left
                            ? l.t('Left hand', 'اليد اليسرى')
                            : l.t('Right hand', 'اليد اليمنى'),
                      ),
                      if (profile.basicInfo.age != null)
                        _DetailRow(
                          label: l.t('Age', 'العمر'),
                          value:
                              '${profile.basicInfo.age} ${profile.basicInfo.ageUnit == 'months' ? l.t('months', 'شهر') : l.t('years', 'سنة')}',
                        ),
                      if (profile.basicInfo.country != null &&
                          profile.basicInfo.country!.isNotEmpty)
                        _DetailRow(
                          label: l.t('Country', 'الدولة'),
                          value: profile.basicInfo.country!,
                        ),
                      _DetailRow(
                        label: l.t('Academic performance', 'الأداء الدراسي'),
                        value: academicLabel,
                      ),
                      _DetailRow(
                        label: l.t(
                          'Questionnaire score',
                          'مجموع الأسئلة العامة',
                        ),
                        value:
                            '${report.generalScore} / ${report.generalMaxScore}',
                      ),
                      _DetailRow(
                        label: l.t(
                          'Writing exercise sample',
                          'عينة تمرين الكتابة',
                        ),
                        value: l.t(
                          '${report.writingTotalStrokes} strokes · ${report.writingTotalSeconds}s',
                          '${report.writingTotalStrokes} مساراً · ${report.writingTotalSeconds} ثانية',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                KhattyPastelCard(
                  background: KhattyColors.surfaceCard,
                  borderColor: KhattyColors.surfaceBorder,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.t(
                          'Reported medical items',
                          'المؤشرات الطبية المسجلة',
                        ),
                        style: text.titleSmall?.copyWith(
                          color: KhattyColors.childInk,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (flaggedItems.isEmpty)
                        Text(
                          l.t(
                            'No medical or developmental concerns were reported.',
                            'لم يتم تسجيل أي ملاحظات طبية أو نمائية في الاستبيان.',
                          ),
                          style: text.bodyMedium?.copyWith(
                            color: KhattyColors.textMuted,
                          ),
                        )
                      else
                        for (final item in flaggedItems) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.circle,
                                  size: 8,
                                  color: KhattyColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(item, style: text.bodyMedium),
                                ),
                              ],
                            ),
                          ),
                        ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: KhattyColors.amberSoft,
                    borderRadius: BorderRadius.circular(KhattyRadii.card),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 20,
                        color: KhattyColors.amber,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l.t(
                            'These screening indicators summarize your questionnaire responses and initial tracing sample to guide practice; they do not constitute a medical diagnosis.',
                            'تلخّص هذه المؤشرات إجابات الاستبيان وعينة التتبع الأولية للمساعدة في التوجيه، ولا تُعدّ تشخيصاً طبياً.',
                          ),
                          style: text.bodySmall?.copyWith(
                            color: KhattyColors.childInk,
                          ),
                        ),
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

class _MetricBox extends StatelessWidget {
  const _MetricBox({
    required this.title,
    required this.value,
    required this.bg,
    required this.fg,
  });

  final String title;
  final String value;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KhattyRadii.clinical),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: text.titleMedium?.copyWith(
              color: fg,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(
              color: KhattyColors.childInk,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: text.bodyMedium?.copyWith(color: KhattyColors.textMuted),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: text.bodyMedium?.copyWith(
              color: KhattyColors.childInk,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
