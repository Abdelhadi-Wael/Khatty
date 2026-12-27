import mongoose from "mongoose";

const basicInfoSchema = new mongoose.Schema(
  {
    completed: { type: Boolean, default: false },
    age: { type: Number },
    ageUnit: { type: String, enum: ["years", "months"], default: "years" },
    birthDate: { type: String },
    country: { type: String, trim: true },
    academicPerformance: {
      type: String,
      enum: ["excellent", "good", "average", "below_average"],
      default: "good",
    },
  },
  { _id: false },
);

const questionnaireStateSchema = new mongoose.Schema(
  {
    completed: { type: Boolean, default: false },
    currentIndex: { type: Number, default: 0 },
    answers: { type: [Number], default: [] },
  },
  { _id: false },
);

const writingTaskSchema = new mongoose.Schema(
  {
    kind: { type: String, required: true },
    prompt: { type: String },
    durationSeconds: { type: Number, default: 0 },
    strokeCount: { type: Number, default: 0 },
    pointCount: { type: Number, default: 0 },
    strokes: { type: mongoose.Schema.Types.Mixed, default: [] },
  },
  { _id: false },
);

const writingStateSchema = new mongoose.Schema(
  {
    completed: { type: Boolean, default: false },
    currentIndex: { type: Number, default: 0 },
    tasks: { type: [writingTaskSchema], default: [] },
  },
  { _id: false },
);

const assessmentReportSchema = new mongoose.Schema(
  {
    medicalFlagsCount: { type: Number, default: 0 },
    flaggedMedicalIndices: { type: [Number], default: [] },
    generalScore: { type: Number, default: 0 },
    generalMaxScore: { type: Number, default: 56 },
    generalDifficultyPct: { type: Number, default: 0 },
    writingTasksCompleted: { type: Number, default: 0 },
    writingTotalStrokes: { type: Number, default: 0 },
    writingTotalSeconds: { type: Number, default: 0 },
    screeningLevel: {
      type: String,
      enum: ["low", "moderate", "elevated"],
      default: "low",
    },
    generatedAt: { type: Date },
  },
  { _id: false },
);

const assessmentStateSchema = new mongoose.Schema(
  {
    completedSteps: { type: Number, default: 0, min: 0, max: 4 },
    onboardingCompleted: { type: Boolean, default: false },
    medical: { type: questionnaireStateSchema, default: () => ({}) },
    general: { type: questionnaireStateSchema, default: () => ({}) },
    writing: { type: writingStateSchema, default: () => ({}) },
    submittedAt: { type: Date },
    report: { type: assessmentReportSchema, default: null },
  },
  { _id: false },
);

const childProfileSchema = new mongoose.Schema(
  {
    user: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User",
      required: true,
      index: true,
    },
    clientId: { type: String, required: true, trim: true },
    name: { type: String, required: true, trim: true },
    avatar: { type: Number, default: 0 },
    hand: { type: String, enum: ["left", "right"], default: "right" },
    language: { type: String, enum: ["ar", "en"], default: "ar" },
    researchCode: { type: String, trim: true, default: null },
    readAloud: { type: Boolean, default: false },
    sounds: { type: Boolean, default: true },
    createdAtClient: { type: Date, default: Date.now },
    basicInfo: { type: basicInfoSchema, default: () => ({}) },
    assessment: { type: assessmentStateSchema, default: () => ({}) },
  },
  { timestamps: true },
);

childProfileSchema.index({ user: 1, clientId: 1 }, { unique: true });

const ChildProfile = mongoose.model("ChildProfile", childProfileSchema);

export default ChildProfile;
