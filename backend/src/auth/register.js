import {
  buildActionLink,
  generateOtpCode,
  hash,
  sendEmail,
} from "./helpers.js";
import User from "../models/user.js";
import bcrypt from "bcryptjs";

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export function buildVerifyEmailHtml(username, verifyCode, verifyLink) {
  return `<!DOCTYPE html>
    <html lang="ar" dir="rtl">
        <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>Khatty - Verify your email</title>
        </head>
        <body style="margin:0; padding:24px 12px; background:#FAF8F5; font-family:Arial,Helvetica,sans-serif; color:#1B1C1A;">
            <div style="width:100%; max-width:560px; margin:0 auto; padding:32px; background:#FFFFFF; border:1px solid #D8D6D2; border-radius:16px;">
                <h1 style="margin:0 0 8px; font-size:24px; line-height:34px; color:#1F3A5F;">تأكيد البريد الإلكتروني | Verify Your Email</h1>
                <p style="margin:0 0 10px; font-size:15px;">مرحباً ${username}،</p>
                <p style="margin:0 0 20px; font-size:14px; line-height:22px; color:#5B5F64;">
                  أهلاً بك في تطبيق خطّي! استخدم رمز التأكيد التالي داخل التطبيق لتفعيل حسابك:
                </p>

                <div style="margin:20px 0; padding:16px; background:#F0F6FF; border:1px solid #C8DDFC; border-radius:12px; text-align:center;">
                  <span style="font-size:32px; font-weight:bold; letter-spacing:8px; color:#1E4FA8; direction:ltr; display:inline-block;">${verifyCode}</span>
                </div>

                <div style="margin:20px 0;">
                  <a href="${verifyLink}" style="display:block; text-align:center; padding:14px 24px; background:#2F73DA; border-radius:10px; font-size:14px; font-weight:bold; color:#FFFFFF; text-decoration:none;">تأكيد البريد الإلكتروني</a>
                </div>

                <p style="margin:16px 0 4px; font-size:12px; color:#5B5F64;">صلاحية الرمز ٢٤ ساعة. إذا لم تقم بإنشاء هذا الحساب يمكنك تجاهل هذه الرسالة.</p>
            </div>
        </body>
    </html>`;
}

const registerUser = async (req, res) => {
  const rawUsername = req.body?.username;
  const rawEmail = req.body?.email;
  const password = req.body?.password;

  const username = typeof rawUsername === "string" ? rawUsername.trim() : "";
  const email =
    typeof rawEmail === "string" ? rawEmail.trim().toLowerCase() : "";

  if (!username || !email || !password) {
    return res
      .status(400)
      .json({ message: "Username, email, and password are required." });
  }

  if (!EMAIL_RE.test(email)) {
    return res
      .status(400)
      .json({ message: "Please provide a valid email address." });
  }

  if (String(password).length < 6) {
    return res
      .status(400)
      .json({ message: "Password must be at least 6 characters long." });
  }

  // Only email must be unique; multiple accounts may share the same display name.
  const alreadyExists = await User.findOne({ email });
  if (alreadyExists) {
    return res
      .status(400)
      .json({ message: "An account with this email already exists." });
  }

  const verifyCode = generateOtpCode();
  const verifyLink = buildActionLink(
    process.env.FRONTEND_VERIFY_URL,
    "/verify",
    verifyCode,
  );

  const created = await User.create({
    username,
    email,
    password: await bcrypt.hash(String(password), 10),
    isVerified: false,
    consentAccepted: false,
    verifyTokenHash: hash(verifyCode),
    verifyTokenExpires: new Date(Date.now() + 24 * 60 * 60 * 1000),
  });

  try {
    await sendEmail(
      email,
      "Khatty - Verification code | رمز تأكيد الحساب",
      buildVerifyEmailHtml(username, verifyCode, verifyLink),
    );
  } catch (error) {
    await User.deleteOne({ _id: created._id });
    throw error;
  }

  return res.status(201).json({
    message:
      "Account created. Please check your email for your 6-digit verification code.",
  });
};

export default registerUser;
