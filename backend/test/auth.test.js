import { test, before, after, beforeEach } from "node:test";
import assert from "node:assert/strict";
import mongoose from "mongoose";
import request from "supertest";
import { MongoMemoryServer } from "mongodb-memory-server";

process.env.NODE_ENV = "test";
process.env.JWT_SECRET = "test-secret";

const { default: app } = await import("../src/app.js");
const { limiter } = await import("../src/routes/authentication.js");
const { default: User } = await import("../src/models/user.js");
const { default: RefreshToken } = await import("../src/models/refreshToken.js");
const { default: ChildProfile } = await import("../src/models/childProfile.js");
const { default: PracticeHistory } = await import(
  "../src/models/practiceHistory.js"
);
const { hash } = await import("../src/auth/helpers.js");

let mongo;
const api = request(app);
const creds = {
  username: "Amr",
  email: "Parent@Example.com",
  password: "S3cure-pass",
};

before(async () => {
  mongo = await MongoMemoryServer.create();
  await mongoose.connect(mongo.getUri());
  await User.init();
  await RefreshToken.init();
  await ChildProfile.init();
  await PracticeHistory.init();
});

after(async () => {
  await mongoose.disconnect();
  await mongo.stop();
});

beforeEach(async () => {
  await User.deleteMany({});
  await RefreshToken.deleteMany({});
  await ChildProfile.deleteMany({});
  await PracticeHistory.deleteMany({});
  await limiter.resetKey("::ffff:127.0.0.1");
  await limiter.resetKey("127.0.0.1");
  await limiter.resetKey("::1");
});

async function setToken(field, token, expiresInMs = 60_000) {
  await User.updateOne(
    { email: creds.email.toLowerCase() },
    {
      [`${field}TokenHash`]: hash(token),
      [`${field}TokenExpires`]: new Date(Date.now() + expiresInMs),
    },
  );
}

async function registerAndVerify() {
  await api.post("/api/auth/register").send(creds).expect(201);
  await setToken("verify", "123456");
  await api
    .post("/api/auth/verify-email")
    .send({ email: creds.email, token: "123456" })
    .expect(200);
}

async function login() {
  const res = await api
    .post("/api/auth/login")
    .send({ email: creds.email, password: creds.password })
    .expect(200);
  const cookie = res.headers["set-cookie"].find((c) =>
    c.startsWith("refreshToken="),
  );
  return { accessToken: res.body.accessToken, cookie };
}

test("health check", async () => {
  const res = await api.get("/api/health").expect(200);
  assert.deepEqual(res.body, { status: "OK" });
});

test("register creates an unverified user with a hashed password", async () => {
  await api.post("/api/auth/register").send(creds).expect(201);
  const user = await User.findOne({ email: "parent@example.com" });
  assert.equal(user.isVerified, false);
  assert.notEqual(user.password, creds.password);
  assert.ok(user.verifyTokenHash);
});

test("register allows duplicate username but rejects duplicate email and missing fields", async () => {
  await api.post("/api/auth/register").send({ email: "a@b.com" }).expect(400);
  await api.post("/api/auth/register").send(creds).expect(201);
  // Same email fails even with a different username.
  await api
    .post("/api/auth/register")
    .send({ ...creds, username: "other" })
    .expect(400);
  // Same username succeeds with a different email!
  await api
    .post("/api/auth/register")
    .send({ ...creds, email: "other@x.com" })
    .expect(201);
});

test("verify-email rejects missing, wrong and expired tokens", async () => {
  await api.post("/api/auth/register").send(creds).expect(201);
  await api.post("/api/auth/verify-email").send({}).expect(400);
  await api.post("/api/auth/verify-email").send({ token: "wrong" }).expect(400);
  await setToken("verify", "999999", -1000);
  await api
    .post("/api/auth/verify-email")
    .send({ email: creds.email, token: "999999" })
    .expect(400);
});

test("resend-verification rotates verification token for unverified user", async () => {
  await api.post("/api/auth/register").send(creds).expect(201);
  const before = await User.findOne({ email: "parent@example.com" });
  await api
    .post("/api/auth/resend-verification")
    .send({ email: creds.email })
    .expect(200);
  const after = await User.findOne({ email: "parent@example.com" });
  assert.notEqual(after.verifyTokenHash, before.verifyTokenHash);
});

test("login is blocked until the email is verified", async () => {
  await api.post("/api/auth/register").send(creds).expect(201);
  await api
    .post("/api/auth/login")
    .send({ email: creds.email, password: creds.password })
    .expect(403);
});

test("login rejects missing fields and wrong credentials", async () => {
  await registerAndVerify();
  await api.post("/api/auth/login").send({ email: creds.email }).expect(400);
  await api
    .post("/api/auth/login")
    .send({ email: creds.email, password: "nope" })
    .expect(401);
  await api
    .post("/api/auth/login")
    .send({ email: "x@y.com", password: "nope" })
    .expect(401);
});

test("login returns an access token and an httpOnly refresh cookie", async () => {
  await registerAndVerify();
  const { accessToken, cookie } = await login();
  assert.ok(accessToken);
  assert.match(cookie, /HttpOnly/i);
  assert.match(cookie, /Path=\/api\/auth/);
});

test("/me needs a valid access token", async () => {
  await registerAndVerify();
  const { accessToken } = await login();
  await api.get("/api/auth/me").expect(401);
  await api
    .get("/api/auth/me")
    .set("Authorization", "Bearer garbage")
    .expect(401);
  const res = await api
    .get("/api/auth/me")
    .set("Authorization", `Bearer ${accessToken}`)
    .expect(200);
  assert.equal(res.body.user.email, "parent@example.com");
});

test("refresh token rotates and can only be used once", async () => {
  await registerAndVerify();
  const { cookie } = await login();
  await api.post("/api/auth/refresh-token").expect(401);
  const res = await api
    .post("/api/auth/refresh-token")
    .set("Cookie", cookie)
    .expect(200);
  assert.ok(res.body.accessToken);
  await api.post("/api/auth/refresh-token").set("Cookie", cookie).expect(401);
});

test("logout revokes the refresh token", async () => {
  await registerAndVerify();
  const { cookie } = await login();
  await api.post("/api/auth/logout").set("Cookie", cookie).expect(200);
  await api.post("/api/auth/refresh-token").set("Cookie", cookie).expect(401);
});

test("forgot-password sets a reset token for a known email", async () => {
  await registerAndVerify();
  await api
    .post("/api/auth/forgot-password")
    .send({ email: creds.email })
    .expect(200);
  const user = await User.findOne({ email: "parent@example.com" });
  assert.ok(user.resetTokenHash);
});

test("forgot-password answers 200 for an unknown email", async () => {
  await api
    .post("/api/auth/forgot-password")
    .timeout(1000)
    .send({ email: "nobody@x.com" })
    .expect(200);
});

test("reset-password changes the password and the token works once", async () => {
  await registerAndVerify();
  await setToken("reset", "654321");
  await api
    .post("/api/auth/reset-password")
    .send({ email: creds.email, token: "654321", newPassword: "N3w-pass" })
    .expect(200);
  await api
    .post("/api/auth/reset-password")
    .send({ email: creds.email, token: "654321", newPassword: "again" })
    .expect(400);
  await api
    .post("/api/auth/login")
    .send({ email: creds.email, password: creds.password })
    .expect(401);
  await api
    .post("/api/auth/login")
    .send({ email: creds.email, password: "N3w-pass" })
    .expect(200);
});

test("auth routes are rate limited to 10 requests per window", async () => {
  for (let i = 0; i < 10; i++) {
    await api
      .post("/api/auth/forgot-password")
      .send({ email: "nobody@x.com" })
      .expect(200);
  }
  await api
    .post("/api/auth/forgot-password")
    .send({ email: "nobody@x.com" })
    .expect(429);
});

test("profiles, incremental assessment progress, report calculation, and history persist in MongoDB across logins", async () => {
  await registerAndVerify();
  const { accessToken } = await login();
  const authHeader = `Bearer ${accessToken}`;

  await api
    .patch("/api/auth/consent")
    .set("Authorization", authHeader)
    .expect(200);

  await api
    .post("/api/profiles")
    .set("Authorization", authHeader)
    .send({
      id: "child-1",
      name: "Omar",
      hand: "right",
      language: "ar",
      avatar: 2,
    })
    .expect(201);

  // Save partial step 1 + partial medical answers (stopped at Q3 of 7).
  await api
    .put("/api/profiles/child-1/assessment")
    .set("Authorization", authHeader)
    .send({
      completedSteps: 1,
      basicInfo: {
        completed: true,
        age: 7,
        ageUnit: "years",
        birthDate: "2019-05-14",
        country: "Egypt",
        academicPerformance: "good",
      },
      medical: {
        completed: false,
        currentIndex: 2,
        answers: [0, 3],
      },
    })
    .expect(200);

  // Log in again and bootstrap -> partial progress is restored verbatim.
  const second = await login();
  const boot = await api
    .get("/api/app/bootstrap")
    .set("Authorization", `Bearer ${second.accessToken}`)
    .expect(200);

  assert.equal(boot.body.user.consentAccepted, true);
  assert.equal(boot.body.profiles.length, 1);
  assert.equal(boot.body.profiles[0].name, "Omar");
  assert.equal(boot.body.profiles[0].assessment.completedSteps, 1);
  assert.deepEqual(boot.body.profiles[0].assessment.medical.answers, [0, 3]);
  assert.equal(boot.body.profiles[0].assessment.medical.currentIndex, 2);

  // Submit full assessment -> real report generated & saved.
  const submitted = await api
    .put("/api/profiles/child-1/assessment")
    .set("Authorization", `Bearer ${second.accessToken}`)
    .send({
      completedSteps: 4,
      medical: {
        completed: true,
        currentIndex: 6,
        answers: [0, 3, 2, 3, 3, 3, 2],
      },
      general: {
        completed: true,
        currentIndex: 13,
        answers: [2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2],
      },
      writing: {
        completed: true,
        currentIndex: 2,
        tasks: [
          { kind: "word", prompt: "Blue", durationSeconds: 12, strokeCount: 4, pointCount: 80 },
          { kind: "letter", prompt: "a", durationSeconds: 6, strokeCount: 2, pointCount: 35 },
          { kind: "connectedSemicircles", durationSeconds: 8, strokeCount: 1, pointCount: 42 },
        ],
      },
      submit: true,
    })
    .expect(200);

  const report = submitted.body.profile.assessment.report;
  assert.equal(report.medicalFlagsCount, 2);
  assert.equal(report.generalScore, 42);
  assert.equal(report.generalDifficultyPct, 75);
  assert.equal(report.screeningLevel, "elevated");
  assert.equal(report.writingTasksCompleted, 3);
  assert.equal(report.writingTotalStrokes, 7);

  // Record a practice challenge event and check bootstrap includes it.
  await api
    .post("/api/profiles/child-1/history/events")
    .set("Authorization", `Bearer ${second.accessToken}`)
    .send({
      type: "challenge",
      data: { number: 1, stars: 3, at: new Date().toISOString() },
    })
    .expect(201);

  const boot2 = await api
    .get("/api/app/bootstrap")
    .set("Authorization", `Bearer ${second.accessToken}`)
    .expect(200);
  assert.equal(boot2.body.historyByProfile["child-1"].challenges.length, 1);
});
