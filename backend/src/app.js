import express from "express";
import cors from "cors";
import helmet from "helmet";
import cookieParser from "cookie-parser";
import authRoutes from "./routes/authentication.js";
import profileRoutes from "./routes/profiles.js";

const app = express();

function resolveCorsOrigin() {
  if (process.env.NODE_ENV !== "production") {
    return true;
  }
  const raw = process.env.CLIENT_URL;
  if (!raw || raw.trim().length === 0) return true;
  const origins = raw.split(",").map((s) => s.trim()).filter(Boolean);
  return origins.length === 1 ? origins[0] : origins;
}

app.use(helmet());
app.use(cors({ origin: resolveCorsOrigin(), credentials: true }));
app.use(express.urlencoded({ extended: false }));
app.use(express.json({ limit: "2mb" }));
app.use(cookieParser());

app.get("/api/health", (req, res) => {
  res.status(200).json({ status: "OK" });
});

app.use("/api/auth", authRoutes);
app.use("/api", profileRoutes);

// Helper HTML pages when verification or reset links are opened directly in a browser.
function renderTokenHelperPage(title, subtitle, token) {
  const safeToken = String(token || "").replace(/[^a-zA-Z0-9_-]/g, "");
  return `<!DOCTYPE html>
  <html lang="ar" dir="rtl">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width,initial-scale=1" />
    <title>${title} | خطي</title>
    <style>
      body{font-family:Arial,sans-serif;background:#FDF9F3;color:#1F3A5F;display:flex;justify-content:center;align-items:center;min-height:100vh;margin:0;padding:20px}
      .card{background:#fff;border:1px solid #DFE5EC;border-radius:20px;padding:28px;max-width:480px;width:100%;text-align:center;box-shadow:0 8px 24px rgba(20,38,58,.08)}
      code{display:block;background:#F5F7FA;padding:12px;border-radius:12px;word-break:break-all;direction:ltr;margin:16px 0;font-size:20px;font-weight:bold;letter-spacing:4px}
    </style>
  </head>
  <body>
    <div class="card">
      <h2>${title}</h2>
      <p>${subtitle}</p>
      <code>${safeToken || "لا يوجد رمز في الرابط"}</code>
      <p style="font-size:13px;color:#5A6B7D">انسخ هذا الرمز والصقه داخل تطبيق خطي.</p>
    </div>
  </body>
  </html>`;
}

app.get("/verify", (req, res) => {
  res.status(200).send(
    renderTokenHelperPage(
      "تأكيد البريد الإلكتروني",
      "استخدم الرمز التالي لتأكيد حسابك في تطبيق خطي:",
      req.query.token,
    ),
  );
});

app.get("/reset", (req, res) => {
  res.status(200).send(
    renderTokenHelperPage(
      "إعادة تعيين كلمة المرور",
      "استخدم الرمز التالي لإعادة تعيين كلمة المرور في تطبيق خطي:",
      req.query.token,
    ),
  );
});

app.use((err, req, res, next) => {
  console.error("Backend error:", err);
  if (res.headersSent) return next(err);
  const status = Number.isInteger(err?.statusCode) ? err.statusCode : 500;
  return res.status(status).json({
    message:
      status >= 500 && !err?.code
        ? "Internal server error."
        : err?.message || "Request failed.",
    ...(err?.code ? { code: err.code } : {}),
  });
});

export default app;
