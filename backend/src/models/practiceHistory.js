import mongoose from "mongoose";

const practiceHistorySchema = new mongoose.Schema(
  {
    user: {
      type: mongoose.Schema.Types.ObjectId,
      ref: "User",
      required: true,
    },
    profileClientId: { type: String, required: true, trim: true },
    attempts: { type: [mongoose.Schema.Types.Mixed], default: [] },
    checks: { type: [mongoose.Schema.Types.Mixed], default: [] },
    challenges: { type: [mongoose.Schema.Types.Mixed], default: [] },
    games: { type: [mongoose.Schema.Types.Mixed], default: [] },
  },
  { timestamps: true },
);

practiceHistorySchema.index({ user: 1, profileClientId: 1 }, { unique: true });

const PracticeHistory = mongoose.model("PracticeHistory", practiceHistorySchema);

export default PracticeHistory;
