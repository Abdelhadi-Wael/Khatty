import User from "../models/user.js";
import RefreshToken from "../models/refreshToken.js";
import {
  assertMailConfigured,
  buildActionLink,
  generateOtpCode,
  hash,
  sendEmail,
} from "./helpers.js";
import bcrypt from "bcryptjs";

function buildResetEmailHtml(username, resetCode, resetLink) {
  return `<!DOCTYPE html>
    <html lang="ar" dir="rtl">
        <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>Khatty - Reset your password</title>
        </head>
        <body style="margin:0; padding:24px 12px; background:#FAF8F5; font-family:Arial,Helvetica,sans-serif; color:#1B1C1A;">
            <div style="width:100%; max-width:560px; margin:0 auto; padding:32px; background:#FFFFFF; border:1px solid #D8D6D2; border-radius:16px;">
                <h1 style="margin:0 0 8px; font-size:24px; line-height:34px; color:#1F3A5F;">إعادة تعيين كلمة المرور | Reset Your Password</h1>
                <p style="margin:0 0 10px; font-size:15px;">مرحباً ${username}،</p>
                <p style="margin:0 0 20px; font-size:14px; line-height:22px; color:#5B5F64;">
                  استخدم رمز الاستعادة التالي داخل تطبيق خطّي لتعيين كلمة مرور جديدة:
                </p>

                <div style="margin:20px 0; padding:16px; background:#F0F6FF; border:1px solid #C8DDFC; border-radius:12px; text-align:center;">
                  <span style="font-size:32px; font-weight:bold; letter-spacing:8px; color:#1E4FA8; direction:ltr; display:inline-block;">${resetCode}</span>
                </div>

                <div style="margin:20px 0;">
                  <a href="${resetLink}" style="display:block; text-align:center; padding:14px 24px; background:#2F73DA; border-radius:10px; font-size:14px; font-weight:bold; color:#FFFFFF; text-decoration:none;">إعادة تعيين كلمة المرور</a>
                </div>

                <p style="margin:16px 0 4px; font-size:12px; color:#5B5F64;">الرمز صالح لمدة ساعة واحدة ويمكن استخدامه مرة واحدة فقط.</p>
            </div>
        </body>
    </html>`;
}

export async function forgotPassword(req, res) {
  const rawEmail = req.body?.email;
  const email =
    typeof rawEmail === "string" ? rawEmail.trim().toLowerCase() : "";
  if (!email) {
    return res.status(400).json({ message: "Email is required." });
  }

  assertMailConfigured();

  const user = await User.findOne({ email });

  if (user) {
    const resetCode = generateOtpCode();
    const resetLink = buildActionLink(
      process.env.FRONTEND_RESET_URL,
      "/reset",
      resetCode,
    );
    user.resetTokenHash = hash(resetCode);
    user.resetTokenExpires = new Date(Date.now() + 60 * 60 * 1000);

    await user.save();

    await sendEmail(
      email,
      "Khatty - Password reset code | رمز استعادة كلمة المرور",
      buildResetEmailHtml(user.username, resetCode, resetLink),
    );
  }

  return res.status(200).json({
    message:
      "If an account with that email exists, a password reset code has been sent.",
  });
}

export async function resetPassword(req, res) {
  const rawToken = req.body?.token;
  const rawEmail = req.body?.email;
  const newPassword = req.body?.newPassword;
  const token = typeof rawToken === "string" ? rawToken.trim() : "";
  const email =
    typeof rawEmail === "string" ? rawEmail.trim().toLowerCase() : "";

  if (!token || !newPassword) {
    return res
      .status(400)
      .json({ message: "Token and new password are required." });
  }

  if (String(newPassword).length < 6) {
    return res
      .status(400)
      .json({ message: "New password must be at least 6 characters long." });
  }

  const filter = {
    resetTokenHash: hash(token),
    resetTokenExpires: { $gt: new Date() },
  };
  if (email) filter.email = email;

  const user = await User.findOne(filter);

  if (user) {
    user.password = await bcrypt.hash(String(newPassword), 10);
    user.resetTokenHash = undefined;
    user.resetTokenExpires = undefined;

    await user.save();
    await RefreshToken.deleteMany({ user: user._id });

    return res.status(200).json({
      message:
        "Your password has been reset. You can now log in with your new password.",
    });
  }

  return res.status(400).json({
    message: "Invalid or expired reset token.",
  });
}
