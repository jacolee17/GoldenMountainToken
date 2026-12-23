/**
 * Golden Mountain Token / GoldenToken — Vercel Serverless Push-Update Endpoint
 *
 * Deployed at: https://goldenmountaintoken.vercel.app/api/update
 *
 * Query params:
 *   edition  = "oss" | "pro"      (default: "oss")
 *   current  = "1.1.0"            (optional; computes updateAvailable server-side)
 *   build    = "6"                (optional; integer build tie-breaker for same semver)
 *   flavor   = "universal"        (optional; selects matching flavor asset if present)
 *
 * Push sources (layered in priority):
 *   1. `process.env.UPDATE_MANIFEST_JSON` (instant Vercel env hot-push without redeploy commit)
 *   2. `public/update-manifest.json` (git-tracked push manifest controlled via Scripts/push_update.sh)
 *   3. GitHub Releases latest API (`jacolee17/GoldenMountainToken` for oss,
 *      `jacolee17/goldentoken-releases` for pro) — automatically merged so publishing
 *      a GitHub Release pushes updates even without editing the manifest.
 */

const fs = require("fs");
const path = require("path");

const DEFAULT_REPOS = {
  oss: "jacolee17/GoldenMountainToken",
  pro: "jacolee17/goldentoken-releases",
};

function setCors(res) {
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Methods", "GET, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, Accept");
  res.setHeader("Content-Type", "application/json; charset=utf-8");
  res.setHeader("Cache-Control", "public, s-maxage=120, stale-while-revalidate=300");
}

function normalizeVersion(raw) {
  if (!raw) return "";
  return String(raw).trim().replace(/^[vV]/, "");
}

/**
 * Semantic version comparator returning -1, 0, or 1.
 * Handles `1.2.0`, `1.10.3`, `1.2.0-beta.1` (prerelease < release).
 */
function compareSemver(aRaw, bRaw) {
  const aStr = normalizeVersion(aRaw);
  const bStr = normalizeVersion(bRaw);
  if (!aStr && !bStr) return 0;
  if (!aStr) return -1;
  if (!bStr) return 1;

  const [aCore, aPre = ""] = aStr.split("-", 2);
  const [bCore, bPre = ""] = bStr.split("-", 2);

  const aParts = aCore.split(".").map((n) => parseInt(n, 10) || 0);
  const bParts = bCore.split(".").map((n) => parseInt(n, 10) || 0);
  const len = Math.max(aParts.length, bParts.length, 3);

  for (let i = 0; i < len; i++) {
    const av = aParts[i] || 0;
    const bv = bParts[i] || 0;
    if (av > bv) return 1;
    if (av < bv) return -1;
  }

  if (!aPre && bPre) return 1;
  if (aPre && !bPre) return -1;
  if (aPre !== bPre) return aPre > bPre ? 1 : -1;
  return 0;
}

function isNewerVersion(remoteVersion, remoteBuild, currentVersion, currentBuild) {
  const cmp = compareSemver(remoteVersion, currentVersion);
  if (cmp > 0) return true;
  if (cmp < 0) return false;
  if (Number.isFinite(remoteBuild) && Number.isFinite(currentBuild) && remoteBuild > 0 && currentBuild > 0) {
    return remoteBuild > currentBuild;
  }
  return false;
}

function readStaticManifest() {
  if (process.env.UPDATE_MANIFEST_JSON) {
    try {
      const parsed = JSON.parse(process.env.UPDATE_MANIFEST_JSON);
      if (parsed && typeof parsed === "object") return parsed;
    } catch {
      // Ignore malformed env override and fall through to file manifest
    }
  }

  const candidates = [
    path.join(__dirname, "..", "public", "update-manifest.json"),
    path.join(process.cwd(), "public", "update-manifest.json"),
  ];
  for (const filePath of candidates) {
    try {
      if (fs.existsSync(filePath)) {
        const raw = fs.readFileSync(filePath, "utf8");
        const parsed = JSON.parse(raw);
        if (parsed && typeof parsed === "object") return parsed;
      }
    } catch {
      // Try next candidate
    }
  }
  return null;
}

function pickGitHubAssets(assets, flavor) {
  const list = Array.isArray(assets) ? assets : [];
  const fl = String(flavor || "universal").toLowerCase();

  const matchFlavor = (name) => {
    const lower = name.toLowerCase();
    if (fl === "universal") {
      return !["claude", "codex", "grok", "workbuddy", "antigravity-only"].some(
        (tag) => lower.includes(`-${tag}-`)
      );
    }
    return lower.includes(fl);
  };

  const zips = list.filter((a) => a && typeof a.name === "string" && a.name.toLowerCase().endsWith(".zip"));
  const dmgs = list.filter((a) => a && typeof a.name === "string" && a.name.toLowerCase().endsWith(".dmg"));
  const zipAsset = zips.find((a) => matchFlavor(a.name)) || zips[0] || null;
  const dmgAsset = dmgs.find((a) => matchFlavor(a.name)) || dmgs[0] || null;

  return {
    downloadUrl: zipAsset ? zipAsset.browser_download_url : (dmgAsset ? dmgAsset.browser_download_url : ""),
    dmgUrl: dmgAsset ? dmgAsset.browser_download_url : "",
  };
}

function parseSha256FromNotes(notes) {
  if (!notes) return "";
  const m = String(notes).match(/\b([a-fA-F0-9]{64})\b/);
  return m ? m[1].toLowerCase() : "";
}

async function fetchLatestGitHubRelease(repo, flavor) {
  if (!repo || typeof fetch !== "function") return null;

  const headers = {
    Accept: "application/vnd.github+json",
    "User-Agent": "GoldenMountainToken-Update-Relay/1.0",
    "X-GitHub-Api-Version": "2022-11-28",
  };
  const token = (process.env.GITHUB_TOKEN || "").trim();
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 5000);
  try {
    const resp = await fetch(`https://api.github.com/repos/${repo}/releases/latest`, {
      method: "GET",
      headers,
      signal: controller.signal,
    });
    if (!resp.ok) return null;
    const data = await resp.json();
    if (!data || data.draft || data.prerelease || !data.tag_name) return null;

    const version = normalizeVersion(data.tag_name);
    const { downloadUrl, dmgUrl } = pickGitHubAssets(data.assets, flavor);
    const body = String(data.body || "").trim();

    return {
      latestVersion: version,
      latestBuild: null,
      publishedAt: data.published_at || data.created_at || "",
      title: data.name || `v${version}`,
      titleZhHant: data.name || `v${version}`,
      titleEn: data.name || `v${version}`,
      notesZh: body,
      notesZhHant: body,
      notesEn: body,
      downloadUrl,
      dmgUrl,
      releaseUrl: data.html_url || `https://github.com/${repo}/releases/tag/${data.tag_name}`,
      sha256: parseSha256FromNotes(body),
      mandatory: false,
      showWidgetBadge: true,
      pushId: `gh-${data.tag_name}`,
      source: "github_release",
    };
  } catch {
    return null;
  } finally {
    clearTimeout(timer);
  }
}

function mergeChannelData(manifestChannel, ghRelease, edition, repo) {
  const fallbackReleaseUrl = `https://github.com/${repo}/releases`;

  if (manifestChannel && manifestChannel.enabled === false) {
    return {
      enabled: false,
      latestVersion: normalizeVersion(manifestChannel.latestVersion || ""),
      latestBuild: Number(manifestChannel.latestBuild) || null,
      publishedAt: manifestChannel.publishedAt || "",
      title: manifestChannel.title || "",
      titleZhHant: manifestChannel.titleZhHant || manifestChannel.title || "",
      titleEn: manifestChannel.titleEn || manifestChannel.title || "",
      notesZh: manifestChannel.notesZh || "",
      notesZhHant: manifestChannel.notesZhHant || manifestChannel.notesZh || "",
      notesEn: manifestChannel.notesEn || manifestChannel.notesZh || "",
      downloadUrl: manifestChannel.downloadUrl || "",
      dmgUrl: manifestChannel.dmgUrl || "",
      releaseUrl: manifestChannel.releaseUrl || fallbackReleaseUrl,
      sha256: manifestChannel.sha256 || "",
      mandatory: false,
      showWidgetBadge: false,
      pushId: manifestChannel.pushId || "disabled",
      source: "manifest_disabled",
    };
  }

  if (manifestChannel && manifestChannel.forceManifest === true) {
    return {
      enabled: true,
      latestVersion: normalizeVersion(manifestChannel.latestVersion || ""),
      latestBuild: Number(manifestChannel.latestBuild) || null,
      publishedAt: manifestChannel.publishedAt || "",
      title: manifestChannel.title || `v${normalizeVersion(manifestChannel.latestVersion)}`,
      titleZhHant: manifestChannel.titleZhHant || manifestChannel.title || `v${normalizeVersion(manifestChannel.latestVersion)}`,
      titleEn: manifestChannel.titleEn || manifestChannel.title || `v${normalizeVersion(manifestChannel.latestVersion)}`,
      notesZh: manifestChannel.notesZh || "",
      notesZhHant: manifestChannel.notesZhHant || manifestChannel.notesZh || "",
      notesEn: manifestChannel.notesEn || manifestChannel.notesZh || "",
      downloadUrl: manifestChannel.downloadUrl || (ghRelease ? ghRelease.downloadUrl : ""),
      dmgUrl: manifestChannel.dmgUrl || (ghRelease ? ghRelease.dmgUrl : ""),
      releaseUrl: manifestChannel.releaseUrl || (ghRelease ? ghRelease.releaseUrl : fallbackReleaseUrl),
      sha256: manifestChannel.sha256 || (ghRelease ? ghRelease.sha256 : ""),
      mandatory: Boolean(manifestChannel.mandatory),
      showWidgetBadge: manifestChannel.showWidgetBadge !== false,
      pushId: manifestChannel.pushId || `manifest-${normalizeVersion(manifestChannel.latestVersion)}`,
      source: "manifest_forced",
    };
  }

  if (!manifestChannel && ghRelease) {
    return { enabled: true, ...ghRelease };
  }

  if (manifestChannel && !ghRelease) {
    const v = normalizeVersion(manifestChannel.latestVersion || "");
    return {
      enabled: true,
      latestVersion: v,
      latestBuild: Number(manifestChannel.latestBuild) || null,
      publishedAt: manifestChannel.publishedAt || "",
      title: manifestChannel.title || `v${v}`,
      titleZhHant: manifestChannel.titleZhHant || manifestChannel.title || `v${v}`,
      titleEn: manifestChannel.titleEn || manifestChannel.title || `v${v}`,
      notesZh: manifestChannel.notesZh || "",
      notesZhHant: manifestChannel.notesZhHant || manifestChannel.notesZh || "",
      notesEn: manifestChannel.notesEn || manifestChannel.notesZh || "",
      downloadUrl: manifestChannel.downloadUrl || "",
      dmgUrl: manifestChannel.dmgUrl || "",
      releaseUrl: manifestChannel.releaseUrl || fallbackReleaseUrl,
      sha256: manifestChannel.sha256 || "",
      mandatory: Boolean(manifestChannel.mandatory),
      showWidgetBadge: manifestChannel.showWidgetBadge !== false,
      pushId: manifestChannel.pushId || `manifest-${v}`,
      source: "manifest",
    };
  }

  if (manifestChannel && ghRelease) {
    const mVer = normalizeVersion(manifestChannel.latestVersion || "");
    const gVer = normalizeVersion(ghRelease.latestVersion || "");
    const cmp = compareSemver(gVer, mVer);

    if (cmp > 0) {
      return { enabled: true, ...ghRelease };
    }
    // Same version or manifest is newer: prefer manifest copy/localization while filling missing asset URLs from GitHub
    const useGhAssets = cmp === 0;
    return {
      enabled: true,
      latestVersion: mVer,
      latestBuild: Number(manifestChannel.latestBuild) || null,
      publishedAt: manifestChannel.publishedAt || (useGhAssets ? ghRelease.publishedAt : ""),
      title: manifestChannel.title || (useGhAssets ? ghRelease.title : `v${mVer}`),
      titleZhHant: manifestChannel.titleZhHant || manifestChannel.title || `v${mVer}`,
      titleEn: manifestChannel.titleEn || manifestChannel.title || `v${mVer}`,
      notesZh: manifestChannel.notesZh || (useGhAssets ? ghRelease.notesZh : ""),
      notesZhHant: manifestChannel.notesZhHant || manifestChannel.notesZh || (useGhAssets ? ghRelease.notesZhHant : ""),
      notesEn: manifestChannel.notesEn || (useGhAssets ? ghRelease.notesEn : manifestChannel.notesZh || ""),
      downloadUrl: manifestChannel.downloadUrl || (useGhAssets ? ghRelease.downloadUrl : ""),
      dmgUrl: manifestChannel.dmgUrl || (useGhAssets ? ghRelease.dmgUrl : ""),
      releaseUrl: manifestChannel.releaseUrl || (useGhAssets ? ghRelease.releaseUrl : fallbackReleaseUrl),
      sha256: manifestChannel.sha256 || (useGhAssets ? ghRelease.sha256 : ""),
      mandatory: Boolean(manifestChannel.mandatory),
      showWidgetBadge: manifestChannel.showWidgetBadge !== false,
      pushId: manifestChannel.pushId || `manifest-${mVer}`,
      source: useGhAssets ? "manifest+github" : "manifest",
    };
  }

  return {
    enabled: false,
    latestVersion: "",
    latestBuild: null,
    publishedAt: "",
    title: "",
    titleZhHant: "",
    titleEn: "",
    notesZh: "",
    notesZhHant: "",
    notesEn: "",
    downloadUrl: "",
    dmgUrl: "",
    releaseUrl: fallbackReleaseUrl,
    sha256: "",
    mandatory: false,
    showWidgetBadge: false,
    pushId: `${edition}-empty`,
    source: "none",
  };
}

async function handler(req, res) {
  setCors(res);

  if (req.method === "OPTIONS") {
    return res.status(204).end();
  }

  if (req.method !== "GET") {
    return res.status(405).json({ ok: false, error: "Method not allowed" });
  }

  const query = req.query || {};
  const rawEdition = String(query.edition || "oss").trim().toLowerCase();
  const edition = rawEdition === "pro" ? "pro" : "oss";
  const current = normalizeVersion(query.current || "");
  const currentBuild = parseInt(String(query.build || "0"), 10) || 0;
  const flavor = String(query.flavor || "universal").trim().toLowerCase();
  const skipGithub = String(query.skip_github || "") === "1";

  const repo =
    edition === "pro"
      ? (process.env.PRO_RELEASE_REPO || DEFAULT_REPOS.pro).trim()
      : (process.env.OSS_RELEASE_REPO || process.env.GITHUB_REPO || DEFAULT_REPOS.oss).trim();

  const rootManifest = readStaticManifest();
  const manifestChannel =
    rootManifest && rootManifest.channels && rootManifest.channels[edition]
      ? rootManifest.channels[edition]
      : null;

  const shouldQueryGithub =
    !skipGithub &&
    !(manifestChannel && manifestChannel.enabled === false) &&
    !(manifestChannel && manifestChannel.forceManifest === true && manifestChannel.downloadUrl);

  const ghRelease = shouldQueryGithub ? await fetchLatestGitHubRelease(repo, flavor) : null;
  const merged = mergeChannelData(manifestChannel, ghRelease, edition, repo);

  const updateAvailable =
    merged.enabled &&
    Boolean(merged.latestVersion) &&
    (current ? isNewerVersion(merged.latestVersion, merged.latestBuild || 0, current, currentBuild) : true);

  return res.status(200).json({
    ok: true,
    edition,
    repo,
    checkedAt: new Date().toISOString(),
    updateAvailable,
    ...merged,
  });
}

handler._internal = {
  normalizeVersion,
  compareSemver,
  isNewerVersion,
  pickGitHubAssets,
  mergeChannelData,
};

module.exports = handler;
