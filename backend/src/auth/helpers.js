import crypto from "node:crypto";
import nodemailer from "nodemailer";

export class MailConfigError extends Error {
  constructor(message) {
    super(message);
    this.name = "MailConfigError";
    this.statusCode = 503;
    this.code = "EMAIL_NOT_CONFIGURED";
  }
}

export class MailDeliveryError extends Error {
  constructor(message) {
    super(message);
    this.name = "MailDeliveryError";
    this.statusCode = 502;
    this.code = "EMAIL_DELIVERY_FAILED";
  }
}

export function getRandomToken() {
  return crypto.randomBytes(32).toString("hex");
}

export function generateOtpCode() {
  return crypto.randomInt(100000, 1000000).toString();
}

export function hash(token) {
  return crypto.createHash("sha256").update(String(token)).digest("hex");
}

export function getJwtSecret() {
  if (process.env.JWT_SECRET && process.env.JWT_SECRET.trim().length > 0) {
    return process.env.JWT_SECRET.trim();
  }
  if (process.env.NODE_ENV === "production") {
    throw new Error("JWT_SECRET must be set in production.");
  }
  return "khatty-dev-jwt-secret";
}

export function buildActionLink(envUrl, fallbackPath, token) {
  const base =
    envUrl && envUrl.trim().length > 0
      ? envUrl.trim()
      : `http://localhost:${process.env.PORT || 3036}${fallbackPath}`;
  const sep = base.includes("?") ? "&" : "?";
  return `${base}${sep}token=${token}`;
}

function hasRealValue(v) {
  if (!v) return false;
  const s = v.trim();
  return s.length > 0 && !s.includes("<") && !s.includes(">");
}

export function isMailConfigured() {
  const hasMailjet =
    hasRealValue(process.env.MAILJET_API_KEY) &&
    hasRealValue(process.env.MAILJET_SECRET_KEY);
  const hasSmtp =
    (hasRealValue(process.env.SMTP_HOST) || hasRealValue(process.env.SMTP_SERVICE)) &&
    hasRealValue(process.env.SMTP_USER) &&
    hasRealValue(process.env.SMTP_PASS);
  return hasMailjet || hasSmtp;
}

export function assertMailConfigured() {
  if (process.env.NODE_ENV === "test") return;
  if (!isMailConfigured()) {
    throw new MailConfigError(
      "Email service is not configured. Set SMTP_HOST/SMTP_SERVICE, SMTP_USER, SMTP_PASS (or MAILJET_API_KEY/MAILJET_SECRET_KEY) in backend/.env.",
    );
  }
}

function createSmtpTransporter() {
  const service = (process.env.SMTP_SERVICE || "").trim();
  const host = (process.env.SMTP_HOST || "").trim();
  const port = Number(process.env.SMTP_PORT) || 587;
  const user = (process.env.SMTP_USER || "").trim();
  const pass = (process.env.SMTP_PASS || "").trim();

  if (service) {
    return nodemailer.createTransport({
      service,
      auth: { user, pass },
    });
  }

  return nodemailer.createTransport({
    host,
    port,
    secure: port === 465,
    auth: { user, pass },
  });
}

async function sendViaMailjet(to, subject, html) {
  const auth = Buffer.from(
    `${process.env.MAILJET_API_KEY}:${process.env.MAILJET_SECRET_KEY}`,
  ).toString("base64");

  const fromEmail =
    (process.env.EMAIL_FROM || "").trim() || "noreply@khatty.app";

  const response = await fetch("https://api.mailjet.com/v3.1/send", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Basic ${auth}`,
    },
    body: JSON.stringify({
      Messages: [
        {
          From: {
            Email: fromEmail,
            Name: "Khatty | خطّي",
          },
          To: [{ Email: to }],
          Subject: subject,
          HTMLPart: html,
        },
      ],
    }),
  });

  if (!response.ok) {
    const body = await response.text();
    throw new MailDeliveryError(`Mailjet error ${response.status}: ${body}`);
  }
}

export async function sendEmail(to, subject, html) {
  if (process.env.NODE_ENV === "test") {
    return;
  }

  assertMailConfigured();

  if (
    hasRealValue(process.env.MAILJET_API_KEY) &&
    hasRealValue(process.env.MAILJET_SECRET_KEY)
  ) {
    try {
      await sendViaMailjet(to, subject, html);
      return;
    } catch (error) {
      if (error instanceof MailDeliveryError) throw error;
      console.error("Error sending email via Mailjet:", error);
      throw new MailDeliveryError("Failed to deliver email via Mailjet.");
    }
  }

  const transporter = createSmtpTransporter();
  const from =
    (process.env.EMAIL_FROM || "").trim() ||
    `Khatty <${process.env.SMTP_USER.trim()}>`;

  try {
    await transporter.sendMail({
      from,
      to,
      subject,
      html,
    });
  } catch (error) {
    console.error("Error sending email via SMTP:", error);
    throw new MailDeliveryError(
      `Failed to deliver email via SMTP: ${error.message || "unknown error"}`,
    );
  }
}
