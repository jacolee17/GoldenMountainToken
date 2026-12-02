/**
 * Golden Mountain Token — Feedback-to-GitHub-Issue Cloudflare Worker
 *
 * Accepts POST JSON from the macOS widget and creates a GitHub Issue on
 * `env.GITHUB_REPO` (default: jacolee17/GoldenMountainToken) without
 * embedding any GitHub token in the distributed client binary.
 */

const ALLOWED_LABELS = new Set(["bug", "enhancement", "question"]);

function jsonResponse(payload, status = 200) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, Accept",
    },
  });
}

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return jsonResponse({ ok: true }, 204);
    }
    if (request.method !== "POST") {
      return jsonResponse({ ok: false, error: "Method not allowed" }, 405);
    }

    if (!env.GITHUB_TOKEN) {
      return jsonResponse({ ok: false, error: "Missing GITHUB_TOKEN secret" }, 500);
    }

    let payload;
    try {
      payload = await request.json();
    } catch {
      return jsonResponse({ ok: false, error: "Invalid JSON body" }, 400);
    }

    const title = String(payload.title || payload.subject || "").trim().slice(0, 200);
    const body = String(payload.body || payload.message || "").trim().slice(0, 8000);
    if (!title && !body) {
      return jsonResponse({ ok: false, error: "Empty feedback" }, 400);
    }

    const rawLabels = Array.isArray(payload.labels)
      ? payload.labels
      : payload.label
        ? [payload.label]
        : [];
    const labels = rawLabels
      .map((item) => String(item).trim().toLowerCase())
      .filter((label) => ALLOWED_LABELS.has(label));

    const repo = (env.GITHUB_REPO || "jacolee17/GoldenMountainToken").trim();
    const issueTitle = title || "[Feedback] Golden Mountain Widget";
    const issueBody = body || issueTitle;

    const ghResp = await fetch(`https://api.github.com/repos/${repo}/issues`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${env.GITHUB_TOKEN}`,
        Accept: "application/vnd.github+json",
        "Content-Type": "application/json",
        "User-Agent": "GoldenMountainToken-Feedback-Worker/1.0",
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
      return jsonResponse(
        { ok: false, error: "GitHub API error", status: ghResp.status, detail: errText.slice(0, 300) },
        502
      );
    }

    const created = await ghResp.json();
    return jsonResponse(
      {
        ok: true,
        issue_number: created.number,
        issue_url: created.html_url,
      },
      201
    );
  },
};
