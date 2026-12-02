/**
 * Golden Mountain Token — Vercel Serverless Feedback-to-GitHub-Issue Endpoint
 *
 * Deployed at: https://<your-project>.vercel.app/api/feedback
 * Required Vercel Environment Variable:
 *   GITHUB_TOKEN  — Fine-grained PAT with `Issues: Read and write` on jacolee17/GoldenMountainToken
 * Optional Vercel Environment Variable:
 *   GITHUB_REPO   — Defaults to "jacolee17/GoldenMountainToken"
 */

const ALLOWED_LABELS = new Set(["bug", "enhancement", "question"]);

function setCors(res) {
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, Accept");
  res.setHeader("Content-Type", "application/json; charset=utf-8");
}

module.exports = async function handler(req, res) {
  setCors(res);

  const repo = (process.env.GITHUB_REPO || "jacolee17/GoldenMountainToken").trim();

  if (req.method === "OPTIONS") {
    return res.status(204).end();
  }

  if (req.method === "GET") {
    return res.status(200).json({
      ok: true,
      service: "GoldenMountainToken feedback-to-github relay",
      repo,
      token_configured: Boolean(process.env.GITHUB_TOKEN),
    });
  }

  if (req.method !== "POST") {
    return res.status(405).json({ ok: false, error: "Method not allowed" });
  }

  const token = (process.env.GITHUB_TOKEN || "").trim();
  if (!token) {
    return res.status(500).json({ ok: false, error: "Missing GITHUB_TOKEN environment variable" });
  }

  let payload = req.body;
  if (typeof payload === "string") {
    try {
      payload = JSON.parse(payload);
    } catch {
      return res.status(400).json({ ok: false, error: "Invalid JSON body" });
    }
  }
  if (!payload || typeof payload !== "object") {
    return res.status(400).json({ ok: false, error: "Missing JSON body" });
  }

  const title = String(payload.title || payload.subject || "").trim().slice(0, 200);
  const body = String(payload.body || payload.message || "").trim().slice(0, 8000);
  if (!title && !body) {
    return res.status(400).json({ ok: false, error: "Empty feedback" });
  }

  const rawLabels = Array.isArray(payload.labels)
    ? payload.labels
    : payload.label
      ? [payload.label]
      : [];
  const labels = rawLabels
    .map((item) => String(item).trim().toLowerCase())
    .filter((label) => ALLOWED_LABELS.has(label));

  const issueTitle = title || "[Feedback] Golden Mountain Widget";
  const issueBody = body || issueTitle;

  try {
    const ghResp = await fetch(`https://api.github.com/repos/${repo}/issues`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${token}`,
        Accept: "application/vnd.github+json",
        "Content-Type": "application/json",
        "User-Agent": "GoldenMountainToken-Feedback-Vercel/1.0",
        "X-GitHub-Api-Version": "2022-11-28",
      },
      body: JSON.stringify({
        title: issueTitle,
        body: issueBody,
        ...(labels.length > 0 ? { labels } : {}),
      }),
    });

    if (!ghResp.ok) {
      const errText = await ghResp.text().catch(() => "");
      return res.status(502).json({
        ok: false,
        error: "GitHub API error",
        status: ghResp.status,
        detail: errText.slice(0, 300),
      });
    }

    const created = await ghResp.json();
    return res.status(201).json({
      ok: true,
      issue_number: created.number,
      issue_url: created.html_url,
    });
  } catch (err) {
    return res.status(502).json({
      ok: false,
      error: "Upstream request failed",
      detail: String(err && err.message ? err.message : err).slice(0, 200),
    });
  }
};
