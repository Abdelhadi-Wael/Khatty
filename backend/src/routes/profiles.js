import { Router } from "express";
import requireAuth from "../auth/requireAuth.js";
import User from "../models/user.js";
import ChildProfile from "../models/childProfile.js";
import PracticeHistory from "../models/practiceHistory.js";
import { computeAssessmentReport } from "../services/assessmentReport.js";

const router = Router();
router.use(requireAuth);

function serializeProfile(doc) {
  return {
    id: doc.clientId,
    name: doc.name,
    avatar: doc.avatar ?? 0,
    hand: doc.hand || "right",
    language: doc.language || "ar",
    researchCode: doc.researchCode ?? null,
    readAloud: Boolean(doc.readAloud),
    sounds: doc.sounds ?? true,
    createdAt: (doc.createdAtClient || doc.createdAt || new Date()).toISOString(),
    basicInfo: doc.basicInfo
      ? {
          completed: Boolean(doc.basicInfo.completed),
          age: doc.basicInfo.age ?? null,
          ageUnit: doc.basicInfo.ageUnit || "years",
          birthDate: doc.basicInfo.birthDate ?? null,
          country: doc.basicInfo.country ?? null,
          academicPerformance: doc.basicInfo.academicPerformance || "good",
        }
      : { completed: false },
    assessment: doc.assessment
      ? {
          completedSteps: doc.assessment.completedSteps ?? 0,
          onboardingCompleted: Boolean(doc.assessment.onboardingCompleted),
          medical: {
            completed: Boolean(doc.assessment.medical?.completed),
            currentIndex: doc.assessment.medical?.currentIndex ?? 0,
            answers: Array.isArray(doc.assessment.medical?.answers)
              ? doc.assessment.medical.answers
              : [],
          },
          general: {
            completed: Boolean(doc.assessment.general?.completed),
            currentIndex: doc.assessment.general?.currentIndex ?? 0,
            answers: Array.isArray(doc.assessment.general?.answers)
              ? doc.assessment.general.answers
              : [],
          },
          writing: {
            completed: Boolean(doc.assessment.writing?.completed),
            currentIndex: doc.assessment.writing?.currentIndex ?? 0,
            tasks: Array.isArray(doc.assessment.writing?.tasks)
              ? doc.assessment.writing.tasks
              : [],
          },
          submittedAt: doc.assessment.submittedAt
            ? doc.assessment.submittedAt.toISOString()
            : null,
          report: doc.assessment.report
            ? {
                medicalFlagsCount: doc.assessment.report.medicalFlagsCount ?? 0,
                flaggedMedicalIndices:
                  doc.assessment.report.flaggedMedicalIndices ?? [],
                generalScore: doc.assessment.report.generalScore ?? 0,
                generalMaxScore: doc.assessment.report.generalMaxScore ?? 56,
                generalDifficultyPct:
                  doc.assessment.report.generalDifficultyPct ?? 0,
                writingTasksCompleted:
                  doc.assessment.report.writingTasksCompleted ?? 0,
                writingTotalStrokes:
                  doc.assessment.report.writingTotalStrokes ?? 0,
                writingTotalSeconds:
                  doc.assessment.report.writingTotalSeconds ?? 0,
                screeningLevel:
                  doc.assessment.report.screeningLevel || "low",
                generatedAt: doc.assessment.report.generatedAt
                  ? doc.assessment.report.generatedAt.toISOString()
                  : null,
              }
            : null,
        }
      : { completedSteps: 0 },
  };
}

function serializeHistory(doc) {
  if (!doc) {
    return { attempts: [], checks: [], challenges: [], games: [] };
  }
  return {
    attempts: doc.attempts ?? [],
    checks: doc.checks ?? [],
    challenges: doc.challenges ?? [],
    games: doc.games ?? [],
  };
}

router.get("/app/bootstrap", async (req, res) => {
  const user = await User.findById(req.user.id).select(
    "username email role consentAccepted",
  );
  if (!user) return res.status(404).json({ message: "User not found." });

  const profiles = await ChildProfile.find({ user: req.user.id }).sort({
    createdAt: 1,
  });
  const histories = await PracticeHistory.find({ user: req.user.id });

  const historyByProfile = {};
  for (const h of histories) {
    historyByProfile[h.profileClientId] = serializeHistory(h);
  }

  return res.status(200).json({
    user: {
      id: user._id,
      username: user.username,
      email: user.email,
      role: user.role,
      consentAccepted: Boolean(user.consentAccepted),
    },
    profiles: profiles.map(serializeProfile),
    historyByProfile,
  });
});

router.post("/profiles", async (req, res) => {
  const body = req.body ?? {};
  const clientId = typeof body.id === "string" ? body.id.trim() : "";
  const name = typeof body.name === "string" ? body.name.trim() : "";

  if (!clientId || !name) {
    return res
      .status(400)
      .json({ message: "Profile id and name are required." });
  }

  const update = {
    user: req.user.id,
    clientId,
    name,
    avatar: Number.isFinite(Number(body.avatar)) ? Number(body.avatar) : 0,
    hand: body.hand === "left" ? "left" : "right",
    language: body.language === "en" ? "en" : "ar",
    researchCode:
      typeof body.researchCode === "string" && body.researchCode.trim()
        ? body.researchCode.trim()
        : null,
    readAloud: Boolean(body.readAloud),
    sounds: body.sounds === undefined ? true : Boolean(body.sounds),
  };

  if (body.createdAt) {
    const parsed = new Date(body.createdAt);
    if (!Number.isNaN(parsed.getTime())) update.createdAtClient = parsed;
  }

  if (body.basicInfo && typeof body.basicInfo === "object") {
    update.basicInfo = body.basicInfo;
  }
  if (body.assessment && typeof body.assessment === "object") {
    update.assessment = body.assessment;
  }

  await User.updateOne(
    { _id: req.user.id, consentAccepted: { $ne: true } },
    { consentAccepted: true, consentAcceptedAt: new Date() },
  );

  const doc = await ChildProfile.findOneAndUpdate(
    { user: req.user.id, clientId },
    { $set: update },
    { returnDocument: "after", upsert: true, setDefaultsOnInsert: true },
  );

  return res.status(201).json({ profile: serializeProfile(doc) });
});

router.patch("/profiles/:profileId", async (req, res) => {
  const { profileId } = req.params;
  const body = req.body ?? {};
  const existing = await ChildProfile.findOne({
    user: req.user.id,
    clientId: profileId,
  });
  if (!existing) {
    return res.status(404).json({ message: "Profile not found." });
  }

  if (typeof body.name === "string" && body.name.trim()) {
    existing.name = body.name.trim();
  }
  if (body.avatar !== undefined && Number.isFinite(Number(body.avatar))) {
    existing.avatar = Number(body.avatar);
  }
  if (body.hand === "left" || body.hand === "right") {
    existing.hand = body.hand;
  }
  if (body.language === "en" || body.language === "ar") {
    existing.language = body.language;
  }
  if (body.researchCode !== undefined) {
    existing.researchCode =
      typeof body.researchCode === "string" && body.researchCode.trim()
        ? body.researchCode.trim()
        : null;
  }
  if (body.readAloud !== undefined) {
    existing.readAloud = Boolean(body.readAloud);
  }
  if (body.sounds !== undefined) {
    existing.sounds = Boolean(body.sounds);
  }
  if (body.basicInfo && typeof body.basicInfo === "object") {
    existing.basicInfo = {
      ...(existing.basicInfo?.toObject?.() ?? existing.basicInfo ?? {}),
      ...body.basicInfo,
    };
  }

  await existing.save();
  return res.status(200).json({ profile: serializeProfile(existing) });
});

router.delete("/profiles/:profileId", async (req, res) => {
  const { profileId } = req.params;
  const deleted = await ChildProfile.findOneAndDelete({
    user: req.user.id,
    clientId: profileId,
  });
  if (!deleted) {
    return res.status(404).json({ message: "Profile not found." });
  }
  await PracticeHistory.deleteOne({
    user: req.user.id,
    profileClientId: profileId,
  });
  return res.status(200).json({ message: "Profile deleted." });
});

router.put("/profiles/:profileId/assessment", async (req, res) => {
  const { profileId } = req.params;
  const body = req.body ?? {};
  const profile = await ChildProfile.findOne({
    user: req.user.id,
    clientId: profileId,
  });
  if (!profile) {
    return res.status(404).json({ message: "Profile not found." });
  }

  if (typeof body.name === "string" && body.name.trim()) {
    profile.name = body.name.trim();
  }
  if (body.hand === "left" || body.hand === "right") {
    profile.hand = body.hand;
  }

  if (body.basicInfo && typeof body.basicInfo === "object") {
    profile.basicInfo = {
      ...(profile.basicInfo?.toObject?.() ?? {}),
      completed:
        body.basicInfo.completed ?? profile.basicInfo?.completed ?? false,
      age: body.basicInfo.age ?? profile.basicInfo?.age,
      ageUnit: body.basicInfo.ageUnit ?? profile.basicInfo?.ageUnit ?? "years",
      birthDate: body.basicInfo.birthDate ?? profile.basicInfo?.birthDate,
      country: body.basicInfo.country ?? profile.basicInfo?.country,
      academicPerformance:
        body.basicInfo.academicPerformance ??
        profile.basicInfo?.academicPerformance ??
        "good",
    };
  }

  if (!profile.assessment) {
    profile.assessment = {};
  }

  if (Number.isInteger(body.completedSteps)) {
    profile.assessment.completedSteps = Math.max(
      profile.assessment.completedSteps ?? 0,
      Math.min(4, body.completedSteps),
    );
  }
  if (typeof body.onboardingCompleted === "boolean") {
    profile.assessment.onboardingCompleted = body.onboardingCompleted;
  }

  if (body.medical && typeof body.medical === "object") {
    profile.assessment.medical = {
      completed:
        body.medical.completed ??
        profile.assessment.medical?.completed ??
        false,
      currentIndex:
        body.medical.currentIndex ??
        profile.assessment.medical?.currentIndex ??
        0,
      answers: Array.isArray(body.medical.answers)
        ? body.medical.answers
        : profile.assessment.medical?.answers ?? [],
    };
  }

  if (body.general && typeof body.general === "object") {
    profile.assessment.general = {
      completed:
        body.general.completed ??
        profile.assessment.general?.completed ??
        false,
      currentIndex:
        body.general.currentIndex ??
        profile.assessment.general?.currentIndex ??
        0,
      answers: Array.isArray(body.general.answers)
        ? body.general.answers
        : profile.assessment.general?.answers ?? [],
    };
  }

  if (body.writing && typeof body.writing === "object") {
    profile.assessment.writing = {
      completed:
        body.writing.completed ??
        profile.assessment.writing?.completed ??
        false,
      currentIndex:
        body.writing.currentIndex ??
        profile.assessment.writing?.currentIndex ??
        0,
      tasks: Array.isArray(body.writing.tasks)
        ? body.writing.tasks
        : profile.assessment.writing?.tasks ?? [],
    };
  }

  if (body.submit === true) {
    profile.assessment.completedSteps = 4;
    profile.assessment.submittedAt = new Date();
    profile.assessment.report = computeAssessmentReport(profile.assessment);
  }

  profile.markModified("basicInfo");
  profile.markModified("assessment");
  await profile.save();

  return res.status(200).json({ profile: serializeProfile(profile) });
});

const HISTORY_FIELDS = {
  attempt: "attempts",
  check: "checks",
  challenge: "challenges",
  game: "games",
};

router.post("/profiles/:profileId/history/events", async (req, res) => {
  const { profileId } = req.params;
  const { type, data } = req.body ?? {};
  const field = HISTORY_FIELDS[type];
  if (!field || !data || typeof data !== "object") {
    return res
      .status(400)
      .json({ message: "Valid history event type and data object are required." });
  }

  const profileExists = await ChildProfile.exists({
    user: req.user.id,
    clientId: profileId,
  });
  if (!profileExists) {
    return res.status(404).json({ message: "Profile not found." });
  }

  const history = await PracticeHistory.findOneAndUpdate(
    { user: req.user.id, profileClientId: profileId },
    { $push: { [field]: data } },
    { returnDocument: "after", upsert: true, setDefaultsOnInsert: true },
  );

  return res.status(201).json({ history: serializeHistory(history) });
});

router.delete("/profiles/:profileId/history", async (req, res) => {
  const { profileId } = req.params;
  await PracticeHistory.deleteOne({
    user: req.user.id,
    profileClientId: profileId,
  });
  return res.status(200).json({ message: "History cleared." });
});

export default router;
