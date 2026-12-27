/// Step 1 basic profile details captured during the initial assessment.
class ChildBasicInfo {
  const ChildBasicInfo({
    this.completed = false,
    this.age,
    this.ageUnit = 'years',
    this.birthDate,
    this.country,
    this.academicPerformance = 'good',
  });

  static const empty = ChildBasicInfo();

  final bool completed;
  final int? age;

  /// `'years'` or `'months'`
  final String ageUnit;

  /// ISO date string `YYYY-MM-DD`
  final String? birthDate;
  final String? country;

  /// `'excellent' | 'good' | 'average' | 'below_average'`
  final String academicPerformance;

  ChildBasicInfo copyWith({
    bool? completed,
    int? Function()? age,
    String? ageUnit,
    String? Function()? birthDate,
    String? Function()? country,
    String? academicPerformance,
  }) => ChildBasicInfo(
    completed: completed ?? this.completed,
    age: age == null ? this.age : age(),
    ageUnit: ageUnit ?? this.ageUnit,
    birthDate: birthDate == null ? this.birthDate : birthDate(),
    country: country == null ? this.country : country(),
    academicPerformance: academicPerformance ?? this.academicPerformance,
  );

  Map<String, dynamic> toJson() => {
    'completed': completed,
    if (age != null) 'age': age,
    'ageUnit': ageUnit,
    if (birthDate != null) 'birthDate': birthDate,
    if (country != null) 'country': country,
    'academicPerformance': academicPerformance,
  };

  factory ChildBasicInfo.fromJson(Map<String, dynamic>? j) {
    if (j == null) return empty;
    return ChildBasicInfo(
      completed: j['completed'] as bool? ?? false,
      age: (j['age'] as num?)?.toInt(),
      ageUnit: (j['ageUnit'] as String?) ?? 'years',
      birthDate: j['birthDate'] as String?,
      country: j['country'] as String?,
      academicPerformance: (j['academicPerformance'] as String?) ?? 'good',
    );
  }
}

/// Resumable state for Step 2 (Medical) or Step 3 (General) questionnaires.
class AssessmentQuestionnaireState {
  const AssessmentQuestionnaireState({
    this.completed = false,
    this.currentIndex = 0,
    this.answers = const [],
  });

  static const empty = AssessmentQuestionnaireState();

  final bool completed;
  final int currentIndex;
  final List<int?> answers;

  AssessmentQuestionnaireState copyWith({
    bool? completed,
    int? currentIndex,
    List<int?>? answers,
  }) => AssessmentQuestionnaireState(
    completed: completed ?? this.completed,
    currentIndex: currentIndex ?? this.currentIndex,
    answers: answers ?? this.answers,
  );

  Map<String, dynamic> toJson() => {
    'completed': completed,
    'currentIndex': currentIndex,
    'answers': answers,
  };

  factory AssessmentQuestionnaireState.fromJson(Map<String, dynamic>? j) {
    if (j == null) return empty;
    final rawAnswers = j['answers'] as List? ?? const [];
    return AssessmentQuestionnaireState(
      completed: j['completed'] as bool? ?? false,
      currentIndex: (j['currentIndex'] as num?)?.toInt() ?? 0,
      answers: [for (final a in rawAnswers) (a as num?)?.toInt()],
    );
  }
}

/// Persisted record for a single tracing prompt in Step 4.
class AssessmentWritingTaskRecord {
  const AssessmentWritingTaskRecord({
    required this.kind,
    this.prompt,
    this.durationSeconds = 0,
    this.strokeCount = 0,
    this.pointCount = 0,
    this.strokes = const [],
  });

  final String kind;
  final String? prompt;
  final int durationSeconds;
  final int strokeCount;
  final int pointCount;
  final List<List<Map<String, num>>> strokes;

  Map<String, dynamic> toJson() => {
    'kind': kind,
    if (prompt != null) 'prompt': prompt,
    'durationSeconds': durationSeconds,
    'strokeCount': strokeCount,
    'pointCount': pointCount,
    'strokes': strokes,
  };

  factory AssessmentWritingTaskRecord.fromJson(Map<String, dynamic> j) =>
      AssessmentWritingTaskRecord(
        kind: (j['kind'] ?? 'word').toString(),
        prompt: j['prompt']?.toString(),
        durationSeconds: (j['durationSeconds'] as num?)?.toInt() ?? 0,
        strokeCount: (j['strokeCount'] as num?)?.toInt() ?? 0,
        pointCount: (j['pointCount'] as num?)?.toInt() ?? 0,
        strokes: [
          for (final s in (j['strokes'] as List? ?? const []))
            if (s is List)
              [
                for (final p in s)
                  if (p is Map)
                    {
                      for (final e in p.entries)
                        if (e.value is num) e.key.toString(): e.value as num,
                    },
              ],
        ],
      );
}

class AssessmentWritingState {
  const AssessmentWritingState({
    this.completed = false,
    this.currentIndex = 0,
    this.tasks = const [],
  });

  static const empty = AssessmentWritingState();

  final bool completed;
  final int currentIndex;
  final List<AssessmentWritingTaskRecord> tasks;

  AssessmentWritingState copyWith({
    bool? completed,
    int? currentIndex,
    List<AssessmentWritingTaskRecord>? tasks,
  }) => AssessmentWritingState(
    completed: completed ?? this.completed,
    currentIndex: currentIndex ?? this.currentIndex,
    tasks: tasks ?? this.tasks,
  );

  Map<String, dynamic> toJson() => {
    'completed': completed,
    'currentIndex': currentIndex,
    'tasks': [for (final t in tasks) t.toJson()],
  };

  factory AssessmentWritingState.fromJson(Map<String, dynamic>? j) {
    if (j == null) return empty;
    return AssessmentWritingState(
      completed: j['completed'] as bool? ?? false,
      currentIndex: (j['currentIndex'] as num?)?.toInt() ?? 0,
      tasks: [
        for (final t in (j['tasks'] as List? ?? const []))
          if (t is Map)
            AssessmentWritingTaskRecord.fromJson(Map<String, dynamic>.from(t)),
      ],
    );
  }
}

/// Real computed screening summary derived from actual stored answers & writing tasks.
class ChildAssessmentReport {
  const ChildAssessmentReport({
    required this.medicalFlagsCount,
    required this.flaggedMedicalIndices,
    required this.generalScore,
    required this.generalMaxScore,
    required this.generalDifficultyPct,
    required this.writingTasksCompleted,
    required this.writingTotalStrokes,
    required this.writingTotalSeconds,
    required this.screeningLevel,
    this.generatedAt,
  });

  final int medicalFlagsCount;
  final List<int> flaggedMedicalIndices;
  final int generalScore;
  final int generalMaxScore;
  final int generalDifficultyPct;
  final int writingTasksCompleted;
  final int writingTotalStrokes;
  final int writingTotalSeconds;

  /// `'low' | 'moderate' | 'elevated'`
  final String screeningLevel;
  final DateTime? generatedAt;

  Map<String, dynamic> toJson() => {
    'medicalFlagsCount': medicalFlagsCount,
    'flaggedMedicalIndices': flaggedMedicalIndices,
    'generalScore': generalScore,
    'generalMaxScore': generalMaxScore,
    'generalDifficultyPct': generalDifficultyPct,
    'writingTasksCompleted': writingTasksCompleted,
    'writingTotalStrokes': writingTotalStrokes,
    'writingTotalSeconds': writingTotalSeconds,
    'screeningLevel': screeningLevel,
    if (generatedAt != null) 'generatedAt': generatedAt!.toIso8601String(),
  };

  factory ChildAssessmentReport.fromJson(Map<String, dynamic> j) =>
      ChildAssessmentReport(
        medicalFlagsCount: (j['medicalFlagsCount'] as num?)?.toInt() ?? 0,
        flaggedMedicalIndices: [
          for (final i in (j['flaggedMedicalIndices'] as List? ?? const []))
            (i as num).toInt(),
        ],
        generalScore: (j['generalScore'] as num?)?.toInt() ?? 0,
        generalMaxScore: (j['generalMaxScore'] as num?)?.toInt() ?? 56,
        generalDifficultyPct: (j['generalDifficultyPct'] as num?)?.toInt() ?? 0,
        writingTasksCompleted:
            (j['writingTasksCompleted'] as num?)?.toInt() ?? 0,
        writingTotalStrokes: (j['writingTotalStrokes'] as num?)?.toInt() ?? 0,
        writingTotalSeconds: (j['writingTotalSeconds'] as num?)?.toInt() ?? 0,
        screeningLevel: (j['screeningLevel'] as String?) ?? 'low',
        generatedAt: j['generatedAt'] is String
            ? DateTime.tryParse(j['generatedAt'] as String)
            : null,
      );

  /// Deterministic fallback computation matching `backend/src/services/assessmentReport.js`.
  static ChildAssessmentReport compute({
    required List<int?> medicalAnswers,
    required List<int?> generalAnswers,
    required List<AssessmentWritingTaskRecord> writingTasks,
  }) {
    const medicalNoIndices = [1, 3, 2, 3, 3, 3, 3];
    const generalWeights = [1, 2, 3, 4, 0];

    final flagged = <int>[];
    for (
      var i = 0;
      i < medicalNoIndices.length && i < medicalAnswers.length;
      i++
    ) {
      final ans = medicalAnswers[i];
      if (ans != null && ans >= 0 && ans != medicalNoIndices[i]) {
        flagged.add(i);
      }
    }

    var score = 0;
    var answeredCount = 0;
    for (var i = 0; i < 14 && i < generalAnswers.length; i++) {
      final ans = generalAnswers[i];
      if (ans != null && ans >= 0 && ans < generalWeights.length) {
        score += generalWeights[ans];
        answeredCount++;
      }
    }

    final pct = answeredCount == 0
        ? 0
        : ((score / (answeredCount * 4)) * 100).round();

    var strokes = 0;
    var seconds = 0;
    for (final t in writingTasks) {
      strokes += t.strokeCount;
      seconds += t.durationSeconds;
    }

    String level = 'low';
    if (pct >= 55 || (pct >= 40 && flagged.length >= 2)) {
      level = 'elevated';
    } else if (pct >= 25 || flagged.isNotEmpty) {
      level = 'moderate';
    }

    return ChildAssessmentReport(
      medicalFlagsCount: flagged.length,
      flaggedMedicalIndices: flagged,
      generalScore: score,
      generalMaxScore: 56,
      generalDifficultyPct: pct,
      writingTasksCompleted: writingTasks.length,
      writingTotalStrokes: strokes,
      writingTotalSeconds: seconds,
      screeningLevel: level,
      generatedAt: DateTime.now().toUtc(),
    );
  }
}

/// Complete initial assessment progress & report state attached to a [Profile].
class ChildAssessmentState {
  const ChildAssessmentState({
    this.completedSteps = 0,
    this.onboardingCompleted = true,
    this.medical = AssessmentQuestionnaireState.empty,
    this.general = AssessmentQuestionnaireState.empty,
    this.writing = AssessmentWritingState.empty,
    this.submittedAt,
    this.report,
  });

  static const emptyCompleted = ChildAssessmentState(onboardingCompleted: true);
  static const emptyInOnboarding = ChildAssessmentState(
    onboardingCompleted: false,
  );

  final int completedSteps;

  /// False while first-run setup + initial assessment is still pending before
  /// entering Home/HandOver completion.
  final bool onboardingCompleted;
  final AssessmentQuestionnaireState medical;
  final AssessmentQuestionnaireState general;
  final AssessmentWritingState writing;
  final DateTime? submittedAt;
  final ChildAssessmentReport? report;

  bool get isSubmitted => submittedAt != null || report != null;

  ChildAssessmentState copyWith({
    int? completedSteps,
    bool? onboardingCompleted,
    AssessmentQuestionnaireState? medical,
    AssessmentQuestionnaireState? general,
    AssessmentWritingState? writing,
    DateTime? Function()? submittedAt,
    ChildAssessmentReport? Function()? report,
  }) => ChildAssessmentState(
    completedSteps: completedSteps ?? this.completedSteps,
    onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    medical: medical ?? this.medical,
    general: general ?? this.general,
    writing: writing ?? this.writing,
    submittedAt: submittedAt == null ? this.submittedAt : submittedAt(),
    report: report == null ? this.report : report(),
  );

  Map<String, dynamic> toJson() => {
    'completedSteps': completedSteps,
    'onboardingCompleted': onboardingCompleted,
    'medical': medical.toJson(),
    'general': general.toJson(),
    'writing': writing.toJson(),
    if (submittedAt != null) 'submittedAt': submittedAt!.toIso8601String(),
    if (report != null) 'report': report!.toJson(),
  };

  factory ChildAssessmentState.fromJson(Map<String, dynamic>? j) {
    if (j == null) return emptyCompleted;
    return ChildAssessmentState(
      completedSteps: (j['completedSteps'] as num?)?.toInt() ?? 0,
      onboardingCompleted: j['onboardingCompleted'] as bool? ?? true,
      medical: AssessmentQuestionnaireState.fromJson(
        j['medical'] is Map
            ? Map<String, dynamic>.from(j['medical'] as Map)
            : null,
      ),
      general: AssessmentQuestionnaireState.fromJson(
        j['general'] is Map
            ? Map<String, dynamic>.from(j['general'] as Map)
            : null,
      ),
      writing: AssessmentWritingState.fromJson(
        j['writing'] is Map
            ? Map<String, dynamic>.from(j['writing'] as Map)
            : null,
      ),
      submittedAt: j['submittedAt'] is String
          ? DateTime.tryParse(j['submittedAt'] as String)
          : null,
      report: j['report'] is Map
          ? ChildAssessmentReport.fromJson(
              Map<String, dynamic>.from(j['report'] as Map),
            )
          : null,
    );
  }
}
