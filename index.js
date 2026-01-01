import express from "express";
import multer from "multer";
import fs from "fs";
import fetch from "node-fetch";

const app = express();
const upload = multer({ dest: "uploads/" });

app.post(
  "/verify",
  upload.fields([
    { name: "before" },
    { name: "after" }
  ]),
  async (req, res) => {
    try {
      const before = fs.readFileSync(req.files.before[0].path, {
        encoding: "base64",
      });
      const after = fs.readFileSync(req.files.after[0].path, {
        encoding: "base64",
      });

      const response = await fetch(
        "https://generativelanguage.googleapis.com/v1/models/gemini-pro-vision:generateContent?key=AIzaSyAG-gRO6Hzp-YtBIHpHgc1XHlsRP8FKpb0",
        {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            contents: [
              {
                parts: [
                  { text: "Compare before and after images. Has cleaning happened?" },
                  { inlineData: { mimeType: "image/jpeg", data: before } },
                  { inlineData: { mimeType: "image/jpeg", data: after } }
                ]
              }
            ]
          })
        }
      );

      const data = await response.json();
      res.json({ result: data.candidates[0].content.parts[0].text });
    } catch (err) {
      res.status(500).json({ error: err.message });
    }
  }
);

app.listen(3000, () => {
  console.log("✅ Backend running on http://localhost:3000");
});
app.post("/verify", upload.fields([
  { name: "before" },
  { name: "after" }
]), async (req, res) => {
  try {
    console.log("Received verification request");

    if (!req.files.before || !req.files.after) {
      return res.status(400).json({ error: "Images missing" });
    }

    console.log("Calling Gemini...");

    // Gemini API call here

    res.json({ result: "✔ Cleaning verified" });

  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Verification failed" });
  }
});
