import User from "../models/user.js";
import {
  assertMailConfigured,
  buildActionLink,
  generateOtpCode,
  hash,
  sendEmail,
} from "./helpers.js";
import { buildVerifyEmailHtml } from "./register.js";

export default async function verifyEmail(req, res) {
  const rawToken = req.body?.token;
  const rawEmail = req.body?.email;
  const token = typeof rawToken === "string" ? rawToken.trim() : "";
  const email =
    typeof rawEmail === "string" ? rawEmail.trim().toLowerCase() : "";

  if (!token) return res.status(400).json({ message: "Token is required." });

  const filter = {
    verifyTokenHash: hash(token),
    verifyTokenExpires: { $gt: new Date() },
  };
  if (email) filter.email = email;

  const user = await User.findOne(filter);
  if (!user) {
    return res.status(400).json({ message: "Token is invalid or expired." });
  }

  user.isVerified = true;
  user.verifyTokenHash = undefined;
  user.verifyTokenExpires = undefined;
  await user.save();

  return res.status(200).json({ message: "Email verified successfully." });
}

export async function resendVerification(req, res) {
  const rawEmail = req.body?.email;
  const email =
    typeof rawEmail === "string" ? rawEmail.trim().toLowerCase() : "";
  if (!email) {
    return res.status(400).json({ message: "Email is required." });
  }

  assertMailConfigured();

  const user = await User.findOne({ email });
  if (user && !user.isVerified) {
    const verifyCode = generateOtpCode();
    const verifyLink = buildActionLink(
      process.env.FRONTEND_VERIFY_URL,
      "/verify",
      verifyCode,
    );
    user.verifyTokenHash = hash(verifyCode);
    user.verifyTokenExpires = new Date(Date.now() + 24 * 60 * 60 * 1000);
    await user.save();

    await sendEmail(
      email,
      "Khatty - Verification code | رمز تأكيد الحساب",
      buildVerifyEmailHtml(user.username, verifyCode, verifyLink),
    );
  }

  return res.status(200).json({
    message:
      "If that account exists and is not yet verified, a verification code has been sent.",
  });
}
