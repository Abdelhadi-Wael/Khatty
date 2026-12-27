// Indices of the "No" option in AssessmentQuestionBank.medicalQuestions (7 items).
const MEDICAL_NO_INDEX = [1, 3, 2, 3, 3, 3, 3];

// Severity weight for AssessmentQuestionBank.generalQuestions options:
// 0: Rarely (1), 1: Sometimes (2), 2: Frequently (3), 3: Always (4), 4: Never (0)
const GENERAL_OPTION_WEIGHTS = [1, 2, 3, 4, 0];

export function computeAssessmentReport(assessment = {}) {
  const medicalAnswers = Array.isArray(assessment.medical?.answers)
    ? assessment.medical.answers
    : [];
  const generalAnswers = Array.isArray(assessment.general?.answers)
    ? assessment.general.answers
    : [];
  const writingTasks = Array.isArray(assessment.writing?.tasks)
    ? assessment.writing.tasks
    : [];

  const flaggedMedicalIndices = [];
  for (let i = 0; i < MEDICAL_NO_INDEX.length; i++) {
    const ans = medicalAnswers[i];
    if (
      typeof ans === "number" &&
      Number.isInteger(ans) &&
      ans >= 0 &&
      ans !== MEDICAL_NO_INDEX[i]
    ) {
      flaggedMedicalIndices.push(i);
    }
  }

  let generalScore = 0;
  let answeredGeneralCount = 0;
  for (let i = 0; i < 14; i++) {
    const ans = generalAnswers[i];
    if (
      typeof ans === "number" &&
      Number.isInteger(ans) &&
      ans >= 0 &&
      ans < GENERAL_OPTION_WEIGHTS.length
    ) {
      generalScore += GENERAL_OPTION_WEIGHTS[ans];
      answeredGeneralCount++;
    }
  }

  const generalMaxScore = Math.max(answeredGeneralCount, 1) * 4;
  const generalDifficultyPct =
    answeredGeneralCount === 0
      ? 0
      : Math.round((generalScore / (answeredGeneralCount * 4)) * 100);

  let writingTotalStrokes = 0;
  let writingTotalSeconds = 0;
  for (const task of writingTasks) {
    writingTotalStrokes += Number(task?.strokeCount) || 0;
    writingTotalSeconds += Number(task?.durationSeconds) || 0;
  }

  const medicalFlagsCount = flaggedMedicalIndices.length;
  let screeningLevel = "low";
  if (
    generalDifficultyPct >= 55 ||
    (generalDifficultyPct >= 40 && medicalFlagsCount >= 2)
  ) {
    screeningLevel = "elevated";
  } else if (generalDifficultyPct >= 25 || medicalFlagsCount >= 1) {
    screeningLevel = "moderate";
  }

  return {
    medicalFlagsCount,
    flaggedMedicalIndices,
    generalScore,
    generalMaxScore: 14 * 4,
    generalDifficultyPct,
    writingTasksCompleted: writingTasks.length,
    writingTotalStrokes,
    writingTotalSeconds,
    screeningLevel,
    generatedAt: new Date(),
  };
}
