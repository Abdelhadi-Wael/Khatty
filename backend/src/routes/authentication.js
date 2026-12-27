import { Router } from "express";
import rateLimit from "express-rate-limit";
import registerUser from "../auth/register.js";
import verifyEmail, { resendVerification } from "../auth/verifyEmail.js";
import { forgotPassword, resetPassword } from "../auth/forgotPassword.js";
import { login, refreshToken, logout } from "../auth/login.js";
import requireAuth from "../auth/requireAuth.js";
import User from "../models/user.js";

const router = Router();

export const limiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 10,
  standardHeaders: "draft-8",
  legacyHeaders: false,
  message: { message: "Too many requests from this IP, please try again later." },
});

router.post("/register", limiter, async (req, res) => await registerUser(req, res));
router.post("/verify-email", limiter, async (req, res) => await verifyEmail(req, res));
router.post(
  "/resend-verification",
  limiter,
  async (req, res) => await resendVerification(req, res),
);
router.post("/forgot-password", limiter, async (req, res) => await forgotPassword(req, res));
router.post("/reset-password", limiter, async (req, res) => await resetPassword(req, res));

router.post("/login", limiter, login);
router.post("/refresh-token", refreshToken);
router.post("/logout", logout);

router.get("/me", requireAuth, async (req, res) => {
  const user = await User.findById(req.user.id).select(
    "username email role consentAccepted",
  );
  if (!user) return res.status(404).json({ message: "User not found." });
  return res.status(200).json({
    user: {
      id: user._id,
      username: user.username,
      email: user.email,
      role: user.role,
      consentAccepted: Boolean(user.consentAccepted),
    },
  });
});

router.patch("/consent", requireAuth, async (req, res) => {
  const user = await User.findByIdAndUpdate(
    req.user.id,
    { consentAccepted: true, consentAcceptedAt: new Date() },
    { returnDocument: "after" },
  ).select("username email role consentAccepted");
  if (!user) return res.status(404).json({ message: "User not found." });
  return res.status(200).json({
    user: {
      id: user._id,
      username: user.username,
      email: user.email,
      role: user.role,
      consentAccepted: Boolean(user.consentAccepted),
    },
  });
});

export default router;
