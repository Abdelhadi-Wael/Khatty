import "dotenv/config";
import mongoose from "mongoose";
import app from "./app.js";
import { isMailConfigured } from "./auth/helpers.js";

const rawConn = (process.env.CONNECTION_STRING || "").trim();
const isPlaceholderConn =
  !rawConn ||
  rawConn.includes("<user>") ||
  rawConn.includes("<password>") ||
  rawConn.includes("<cluster>");

if (isPlaceholderConn) {
  console.error(
    "\n[ERROR] CONNECTION_STRING in backend/.env is missing or still uses placeholder values.\n" +
      "Set a real MongoDB URI (e.g. MongoDB Atlas mongodb+srv://... or mongodb://127.0.0.1:27017/khatty) in backend/.env before starting the server.\n",
  );
  process.exit(1);
}

try {
  await mongoose.connect(rawConn);
  console.log("Connected to MongoDB successfully.");
} catch (error) {
  console.error("Error connecting to MongoDB:", error);
  process.exit(1);
}

if (!isMailConfigured()) {
  console.warn(
    "\n[WARNING] Email delivery is not configured in backend/.env.\n" +
      "Registration and password reset will return 503 EMAIL_NOT_CONFIGURED until you set SMTP_* (e.g. Gmail App Password) or MAILJET_* in backend/.env.\n",
  );
}

const PORT = process.env.PORT || 3036;
app.listen(PORT, () => {
  console.log(`Server is running on port ${PORT}`);
});
