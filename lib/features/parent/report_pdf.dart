import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/app_info.dart';
import '../../core/models/assessment_state.dart';
import '../../core/models/profile.dart';
import '../assessment/assessment_models.dart';
import 'ai_screening_client.dart';
import 'handwriting_summary.dart';

/// Generates a clean, structured, printable Khatty PDF report matching the
/// in-app Parent Results and Initial Assessment report design (with Cairo font
/// for Arabic RTL and English LTR).
Future<Uint8List> buildParentReportPdf(
  Profile profile,
  HandwritingSummary summary, {
  AiScreeningResult? aiScreening,
  DateTime? generatedAt,
}) async {
  final isAr = profile.language.isArabic;
  String t(String en, String ar) => isAr ? ar : en;

  pw.ThemeData? pdfTheme;
  try {
    final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Cairo-Regular.ttf'),
    );
    final bold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Cairo-Bold.ttf'),
    );
    pdfTheme = pw.ThemeData.withFont(base: regular, bold: bold);
  } catch (_) {
    // Pure-Dart unit tests without Flutter asset bindings fall back to default.
  }

  final doc = pw.Document(
    title: t(
      "${profile.name}'s Khatty Progress Report",
      'تقرير تقدّم الخط - ${profile.name}',
    ),
    author: t(AppInfo.displayName, 'خطي'),
    theme: pdfTheme,
  );
  final when = (generatedAt ?? DateTime.now()).toLocal();
  final dateLabel =
      '${when.year}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}';

  const brandBlue = PdfColor.fromInt(0xFF2F73DA);
  const navy = PdfColor.fromInt(0xFF1F3A5F);
  const muted = PdfColor.fromInt(0xFF5A6B7D);
  const border = PdfColor.fromInt(0xFFDFE5EC);
  const softBg = PdfColor.fromInt(0xFFF5F7FA);
  const softBlue = PdfColor.fromInt(0xFFE6EFFD);
  const softGreen = PdfColor.fromInt(0xFFDDF3EB);
  const greenInk = PdfColor.fromInt(0xFF1B7A54);
  const softPurple = PdfColor.fromInt(0xFFF0E8FF);
  const purpleInk = PdfColor.fromInt(0xFF6B3FA0);
  const amberBg = PdfColor.fromInt(0xFFFCEBCF);
  const amberInk = PdfColor.fromInt(0xFF9A5A0A);
  const redBg = PdfColor.fromInt(0xFFFBE3E1);
  const redInk = PdfColor.fromInt(0xFFC2453F);

  String pct(double v) => '${(v * 100).round()}%';

  pw.Widget statCard(String value, String label, PdfColor bg, PdfColor fg) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: pw.BoxDecoration(
          color: bg,
          borderRadius: pw.BorderRadius.circular(10),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 15,
                fontWeight: pw.FontWeight.bold,
                color: fg,
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              label,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 9, color: navy),
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget metricBar(
    String label,
    double value, {
    PdfColor color = brandBlue,
  }) {
    final filled = (value.clamp(0.0, 1.0) * 100).round();
    final remaining = 100 - filled;
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 7),
      child: pw.Row(
        children: [
          pw.SizedBox(
            width: 145,
            child: pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 10.5, color: navy),
            ),
          ),
          pw.Expanded(
            child: pw.Container(
              height: 8,
              decoration: pw.BoxDecoration(
                color: softBg,
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Row(
                children: [
                  if (filled > 0)
                    pw.Expanded(
                      flex: filled,
                      child: pw.Container(
                        decoration: pw.BoxDecoration(
                          color: color,
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  if (remaining > 0) pw.Spacer(flex: remaining),
                ],
              ),
            ),
          ),
          pw.SizedBox(width: 10),
          pw.SizedBox(
            width: 36,
            child: pw.Text(
              pct(value),
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
                color: navy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  final assessment = profile.assessment;
  final assessmentReport = assessment.isSubmitted
      ? (assessment.report ??
            ChildAssessmentReport.compute(
              medicalAnswers: assessment.medical.answers,
              generalAnswers: assessment.general.answers,
              writingTasks: assessment.writing.tasks,
            ))
      : null;

  final flaggedMedicalDescriptions = <String>[];
  if (assessmentReport != null) {
    final medQuestions = AssessmentQuestionBank.medicalQuestions;
    for (final idx in assessmentReport.flaggedMedicalIndices) {
      if (idx >= 0 && idx < medQuestions.length) {
        final q = medQuestions[idx];
        final prompt = isAr ? q.promptAr : q.promptEn;
        final opts = isAr ? q.optionsAr : q.optionsEn;
        final ansIdx = idx < assessment.medical.answers.length
            ? assessment.medical.answers[idx]
            : null;
        final ansText = (ansIdx != null && ansIdx >= 0 && ansIdx < opts.length)
            ? opts[ansIdx]
            : t('Yes', 'نعم');
        flaggedMedicalDescriptions.add('$prompt - $ansText');
      }
    }
  }

  final academicLabel = switch (profile.basicInfo.academicPerformance) {
    'excellent' => t('Excellent', 'ممتاز'),
    'average' => t('Average', 'متوسط'),
    'below_average' => t('Below average', 'أقل من المتوسط'),
    _ => t('Good', 'جيد'),
  };

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      textDirection: isAr ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      footer: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 12),
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: amberBg,
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Text(
          t(
            'Disclaimer: These metrics are educational practice indicators '
                'and do not constitute a medical diagnosis.',
            'تنويه: هذه المؤشرات تعليمية لمتابعة التمرين ولا تُعد تشخيصاً طبياً.',
          ),
          style: const pw.TextStyle(fontSize: 9, color: amberInk),
        ),
      ),
      build: (context) => [
        // Top Brand Header Banner
        pw.Container(
          padding: const pw.EdgeInsets.all(16),
          decoration: pw.BoxDecoration(
            color: brandBlue,
            borderRadius: pw.BorderRadius.circular(12),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    t(
                      'Khatty - Handwriting Helper',
                      'خطّي - رفيق تعلّم الكتابة',
                    ),
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    t(
                      'Child Progress & Screening Report',
                      'تقرير متابعة التقدّم والفحص الأولي',
                    ),
                    style: const pw.TextStyle(
                      fontSize: 11.5,
                      color: PdfColors.white,
                    ),
                  ),
                ],
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Text(
                  t('Date: $dateLabel', 'التاريخ: $dateLabel'),
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: navy,
                  ),
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 14),

        // Child Identity Card
        pw.Container(
          padding: const pw.EdgeInsets.all(14),
          decoration: pw.BoxDecoration(
            color: softBg,
            border: pw.Border.all(color: border, width: 0.8),
            borderRadius: pw.BorderRadius.circular(10),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    profile.researchCode != null
                        ? '${profile.name} (${t('Code', 'الرمز')} ${profile.researchCode})'
                        : profile.name,
                    style: pw.TextStyle(
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                      color: navy,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    [
                      profile.hand == Hand.left
                          ? t('Left-handed', 'يكتب باليد اليسرى')
                          : t('Right-handed', 'يكتب باليد اليمنى'),
                      if (profile.basicInfo.age != null)
                        '${t('Age', 'العمر')}: ${profile.basicInfo.age} ${profile.basicInfo.ageUnit == 'months' ? t('months', 'شهر') : t('years', 'سنة')}',
                      if (profile.basicInfo.country != null &&
                          profile.basicInfo.country!.isNotEmpty)
                        profile.basicInfo.country!,
                      if (profile.basicInfo.completed)
                        '${t('Academic', 'الأداء')}: $academicLabel',
                    ].join(' - '),
                    style: const pw.TextStyle(fontSize: 10, color: muted),
                  ),
                ],
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: pw.BoxDecoration(
                  color: summary.onTrack ? softGreen : softBlue,
                  borderRadius: pw.BorderRadius.circular(999),
                ),
                child: pw.Text(
                  summary.onTrack
                      ? t('On track', 'على المسار الصحيح')
                      : t('Building skills', 'قيد التطوّر'),
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: summary.onTrack ? greenInk : brandBlue,
                  ),
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 16),

        // KPI Summary Cards
        pw.Row(
          children: [
            statCard(
              '${summary.lettersPractised} / ${summary.totalLetters}',
              t('Letters copied', 'الحروف المنسوخة'),
              softBlue,
              brandBlue,
            ),
            pw.SizedBox(width: 8),
            statCard(
              '${summary.wordsPractised} / ${summary.totalWords}',
              t('Words practised', 'الكلمات المتدرّب عليها'),
              softPurple,
              purpleInk,
            ),
            pw.SizedBox(width: 8),
            statCard(
              '${summary.totalStars}',
              t('Total stars', 'مجموع النجوم'),
              amberBg,
              amberInk,
            ),
            pw.SizedBox(width: 8),
            statCard(
              summary.lettersPractised == 0
                  ? '0.0 / 3'
                  : '${summary.avgStars.toStringAsFixed(1)} / 3',
              t('Average stars', 'متوسط النجوم'),
              softGreen,
              greenInk,
            ),
          ],
        ),
        pw.SizedBox(height: 16),

        // Initial Assessment Screening Summary (when completed)
        if (assessmentReport != null) ...[
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: border, width: 0.8),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      t('Initial Screening Report', 'نتائج التقييم الأولي'),
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        color: navy,
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: pw.BoxDecoration(
                        color: assessmentReport.screeningLevel == 'elevated'
                            ? redBg
                            : assessmentReport.screeningLevel == 'moderate'
                            ? amberBg
                            : softGreen,
                        borderRadius: pw.BorderRadius.circular(999),
                      ),
                      child: pw.Text(
                        switch (assessmentReport.screeningLevel) {
                          'elevated' => t(
                            'Elevated indicators',
                            'مؤشرات مرتفعة',
                          ),
                          'moderate' => t(
                            'Moderate indicators',
                            'مؤشرات متوسطة',
                          ),
                          _ => t('Low indicators', 'مؤشرات منخفضة'),
                        },
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: assessmentReport.screeningLevel == 'elevated'
                              ? redInk
                              : assessmentReport.screeningLevel == 'moderate'
                              ? amberInk
                              : greenInk,
                        ),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 10),
                pw.Row(
                  children: [
                    statCard(
                      '${assessmentReport.medicalFlagsCount} / 7',
                      t('Medical factors', 'العوامل الطبية'),
                      softBlue,
                      navy,
                    ),
                    pw.SizedBox(width: 8),
                    statCard(
                      '${assessmentReport.generalDifficultyPct}%',
                      t('Writing difficulty', 'صعوبة الكتابة'),
                      softPurple,
                      purpleInk,
                    ),
                    pw.SizedBox(width: 8),
                    statCard(
                      '${assessmentReport.generalScore} / ${assessmentReport.generalMaxScore}',
                      t('Questionnaire score', 'مجموع الأسئلة'),
                      amberBg,
                      amberInk,
                    ),
                    pw.SizedBox(width: 8),
                    statCard(
                      '${assessmentReport.writingTasksCompleted} / 3',
                      t('Tracing tasks', 'تمارين التتبع'),
                      softGreen,
                      greenInk,
                    ),
                  ],
                ),
                if (flaggedMedicalDescriptions.isNotEmpty) ...[
                  pw.SizedBox(height: 10),
                  pw.Text(
                    t('Reported medical items:', 'المؤشرات الطبية المسجلة:'),
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: navy,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  for (final item in flaggedMedicalDescriptions)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 2),
                      child: pw.Text(
                        '- $item',
                        style: const pw.TextStyle(fontSize: 9.5, color: muted),
                      ),
                    ),
                ],
              ],
            ),
          ),
          pw.SizedBox(height: 16),
        ],

        // Handwriting Skill Indicators
        pw.Container(
          padding: const pw.EdgeInsets.all(14),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: border, width: 0.8),
            borderRadius: pw.BorderRadius.circular(10),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                t('Handwriting Skill Indicators', 'مؤشرات مهارات الخط'),
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: navy,
                ),
              ),
              pw.SizedBox(height: 10),
              if (!summary.hasData)
                pw.Text(
                  t(
                    'No scored practice sessions recorded yet.',
                    'لا توجد جلسات تمرين مسجلة بعد.',
                  ),
                  style: const pw.TextStyle(fontSize: 10.5, color: muted),
                )
              else ...[
                metricBar(t('Shape clarity', 'وضوح الشكل'), summary.shape),
                metricBar(
                  t('Letter size control', 'التحكم بالحجم'),
                  summary.size,
                ),
                metricBar(
                  t('Baseline alignment', 'الالتزام بالسطر'),
                  summary.baseline,
                ),
                metricBar(
                  t('Stroke order & direction', 'ترتيب واتجاه الخطوات'),
                  summary.strokes,
                ),
                metricBar(
                  t('Practice consistency', 'الانتظام في التمرين'),
                  summary.consistency,
                ),
              ],
            ],
          ),
        ),

        // AI Motor Screening Section (when >= 5 attempts exist)
        if (aiScreening != null) ...[
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: border, width: 0.8),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  t('Motor Screening Breakdown', 'تفاصيل الفحص الحركي'),
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: navy,
                  ),
                ),
                pw.SizedBox(height: 10),
                metricBar(
                  t('Fine motor control', 'التحكّم الحركي الدقيق'),
                  aiScreening.fineMotor,
                  color: purpleInk,
                ),
                metricBar(
                  t('Visual-motor integration', 'التآزر البصري الحركي'),
                  aiScreening.visualMotor,
                  color: purpleInk,
                ),
                metricBar(
                  t('Spatial awareness', 'الوعي المكاني'),
                  aiScreening.spatial,
                  color: purpleInk,
                ),
                metricBar(
                  t('Writing fluency', 'طلاقة الكتابة'),
                  aiScreening.fluency,
                  color: purpleInk,
                ),
              ],
            ),
          ),
        ],

        if (summary.trend.length >= 2) ...[
          pw.SizedBox(height: 16),
          pw.Text(
            t('Recent Session Trend', 'تطوّر الجلسات الأخيرة'),
            style: pw.TextStyle(
              fontSize: 12.5,
              fontWeight: pw.FontWeight.bold,
              color: navy,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: navy,
            ),
            cellStyle: const pw.TextStyle(fontSize: 10, color: navy),
            headerDecoration: const pw.BoxDecoration(color: softBg),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 6,
            ),
            headers: [for (final p in summary.trend) p.shortLabel],
            data: [
              [for (final p in summary.trend) pct(p.score)],
            ],
          ),
        ],
      ],
    ),
  );

  return doc.save();
}
