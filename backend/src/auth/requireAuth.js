import jwt from "jsonwebtoken";
import { getJwtSecret } from "./helpers.js";

// Protects a route: expects "Authorization: Bearer <accessToken>".
// On success sets req.user = { id, role }.
export default function requireAuth(req, res, next) {
  const header = req.headers.authorization ?? "";
  const [scheme, token] = header.split(" ");

  if (scheme !== "Bearer" || !token) {
    return res.status(401).json({ message: "Missing access token." });
  }

  try {
    const payload = jwt.verify(token, getJwtSecret());
    req.user = { id: payload.sub, role: payload.role };
    return next();
  } catch {
    return res.status(401).json({ message: "Invalid or expired access token." });
  }
}
