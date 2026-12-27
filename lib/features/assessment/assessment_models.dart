import '../../core/i18n/l10n.dart';

/// A single bilingual question used in Step 2 (Medical) and Step 3 (General).
class AssessmentQuestion {
  const AssessmentQuestion({
    required this.promptEn,
    required this.promptAr,
    required this.optionsEn,
    required this.optionsAr,
  });

  final String promptEn;
  final String promptAr;
  final List<String> optionsEn;
  final List<String> optionsAr;

  String prompt(L10n l) => l.t(promptEn, promptAr);

  List<String> options(L10n l) => l.isAr ? optionsAr : optionsEn;
}

/// Question banks for the Initial Assessment flow.
abstract final class AssessmentQuestionBank {
  static const List<AssessmentQuestion> medicalQuestions = [
    AssessmentQuestion(
      promptEn: 'Visual Impairment / Difficulty?',
      promptAr: 'هل يعاني الطفل من ضعف أو صعوبة في الإبصار؟',
      optionsEn: ['Yes', 'No'],
      optionsAr: ['نعم', 'لا'],
    ),
    AssessmentQuestion(
      promptEn: 'Behavioral Problems?',
      promptAr: 'هل توجد مشكلات سلوكية؟',
      optionsEn: ['Yes Severe', 'Yes Moderate', 'Yes Mild', 'No'],
      optionsAr: ['نعم - شديدة', 'نعم - متوسطة', 'نعم - خفيفة', 'لا'],
    ),
    AssessmentQuestion(
      promptEn: 'Epilepsy?',
      promptAr: 'هل توجد نوبات صرع؟',
      optionsEn: [
        'Yes After 2 years less than 2 episode',
        'Yes After 2 years more than 2 episode',
        'No',
      ],
      optionsAr: [
        'نعم - بعد عمر سنتين (أقل من نوبتين)',
        'نعم - بعد عمر سنتين (أكثر من نوبتين)',
        'لا',
      ],
    ),
    AssessmentQuestion(
      promptEn: 'Auditory Impairment / Difficulty?',
      promptAr: 'هل يعاني الطفل من ضعف أو صعوبة في السمع؟',
      optionsEn: ['Yes Mild', 'Yes Moderate', 'Yes Severe', 'No'],
      optionsAr: ['نعم - خفيف', 'نعم - متوسط', 'نعم - شديد', 'لا'],
    ),
    AssessmentQuestion(
      promptEn: 'Preferred Hand Injury (dominant hand injury)?',
      promptAr: 'هل تعرّضت اليد المفضّلة للكتابة لإصابة؟',
      optionsEn: [
        'Yes Partially Recovered',
        'Yes Not Recovered',
        'Yes Completely Recovered',
        'No',
      ],
      optionsAr: [
        'نعم - تعافى جزئياً',
        'نعم - لم يتعافَ',
        'نعم - تعافى تماماً',
        'لا',
      ],
    ),
    AssessmentQuestion(
      promptEn: 'Developmental Delay?',
      promptAr: 'هل يوجد تأخر في النمو؟',
      optionsEn: ['Yes Mild', 'Yes Moderate', 'Yes Severe', 'No'],
      optionsAr: ['نعم - خفيف', 'نعم - متوسط', 'نعم - شديد', 'لا'],
    ),
    AssessmentQuestion(
      promptEn: 'Hyperactivity?',
      promptAr: 'هل يوجد فرط حركة؟',
      optionsEn: ['Yes Mild', 'Yes Moderate', 'Yes Severe', 'No'],
      optionsAr: ['نعم - خفيف', 'نعم - متوسط', 'نعم - شديد', 'لا'],
    ),
  ];

  static const List<String> _freqEn = [
    'Rarely',
    'Sometimes',
    'Frequently',
    'Always',
    'Never',
  ];

  static const List<String> _freqAr = [
    'نادراً',
    'أحياناً',
    'كثيراً',
    'دائماً',
    'أبداً',
  ];

  static const List<AssessmentQuestion> generalQuestions = [
    AssessmentQuestion(
      promptEn: 'Do you miss letters or words when writing too quickly?',
      promptAr: 'هل يفوّت الطفل حروفاً أو كلمات عند الكتابة بسرعة؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
    AssessmentQuestion(
      promptEn: 'Do you have difficulties with holding and controlling a writing tool?',
      promptAr: 'هل يواجه صعوبة في مسك القلم والتحكم به؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
    AssessmentQuestion(
      promptEn: 'Over the last few years, have you seen zero or very little improvement in your handwriting?',
      promptAr: 'خلال السنوات الأخيرة، هل لاحظتَ تحسناً ضئيلاً جداً أو معدوماً في خطه؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
    AssessmentQuestion(
      promptEn: 'Have you difficulty in writing on a line and within margins?',
      promptAr: 'هل يجد صعوبة في الكتابة على السطر وداخل الهوامش؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
    AssessmentQuestion(
      promptEn: 'Are you making spelling errors in homework assignments?',
      promptAr: 'هل يرتكب أخطاءً إملائية في الواجبات المنزلية؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
    AssessmentQuestion(
      promptEn:
          'Do you have difficulty copying text from blackboard or whiteboard?',
      promptAr: 'هل يواجه صعوبة في نقل النص من السبورة؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
    AssessmentQuestion(
      promptEn:
          'Is your writing process very slow or labored compared with peers?',
      promptAr: 'هل عملية الكتابة لديه بطيئة جداً أو مجهدة مقارنةً بأقرانه؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
    AssessmentQuestion(
      promptEn:
          'Do you have inconsistencies in letter size and shape while writing?',
      promptAr: 'هل يوجد عدم تناسق في حجم الحروف وأشكالها أثناء الكتابة؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
    AssessmentQuestion(
      promptEn: 'Do you have difficulty following grammar rules when writing, but not when speaking?',
      promptAr: 'هل يواجه صعوبة في تطبيق القواعد النحوية عند الكتابة — وليس عند التحدث؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
    AssessmentQuestion(
      promptEn: 'Has your handwriting become illegible or messy?',
      promptAr: 'هل أصبح خطه غير مقروء أو غير مرتب؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
    AssessmentQuestion(
      promptEn: 'Do you have trouble with hand-eye coordination activities, such as catching or throwing a ball?',
      promptAr: 'هل يواجه صعوبة في الأنشطة التي تتطلب تآزراً بين اليد والعين، مثل التقاط الكرة أو رميها؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
    AssessmentQuestion(
      promptEn: 'Do you have trouble maintaining consistent spacing between words and letters?',
      promptAr:
          'هل يواجه صعوبة في الحفاظ على مسافات متساوية بين الكلمات والحروف؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
    AssessmentQuestion(
      promptEn: 'Do you have difficulty distinguishing between similar-looking letters or numbers?',
      promptAr:
          'هل يجد صعوبة في التمييز بين الحروف أو الأرقام المتشابهة في الشكل؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
    AssessmentQuestion(
      promptEn: 'Are you misplacing upper case letters and lower case letters?',
      promptAr: 'هل يخلط بين أشكال الحروف الكبيرة والصغيرة أو مواضعها؟',
      optionsEn: _freqEn,
      optionsAr: _freqAr,
    ),
  ];
}
