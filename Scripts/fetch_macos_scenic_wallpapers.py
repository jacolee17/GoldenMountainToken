#!/usr/bin/env python3
"""Fetch official Apple scenic macOS version wallpapers into a local cache when missing.

Reads ONLY Apple's own local system catalogs already present on macOS:
  1. /System/Library/AssetsV2/com_apple_MobileAsset_DesktopPicture/com_apple_MobileAsset_DesktopPicture.xml
     (5K/6K dynamic scenic .heic archives for Big Sur, Catalina, Mojave, High Sierra, Sierra, El Capitan, Yosemite, ...)
  2. /System/Library/Desktop Pictures/*.madesktop (mobileAssetID -> display name mapping)
  3. /Library/Application Support/com.apple.idleassetsd/Customer/entries.json
     (fallback high-res scenic preview stills for Golden Gate, Tahoe, Sequoia Sunrise, Sonoma Horizon, ...)

Strictly excludes abstract / graphic / solid / gradient wallpapers (e.g. Ventura Graphic,
Monterey Graphic, Big Sur Graphic, bare Sonoma abstract wave, Hello, Solar Gradients).
"""

import argparse
import json
import os
import pathlib
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

CACHE_DIR = pathlib.Path.home() / "Library/Caches/gmt-macos-scenic-wallpapers"

REJECT_TOKENS = (
    "solid colors", "solid ", "graphic", "abstract", "gradient", "chroma",
    "hello", "macintosh", "studio", "iridescence", "accent", "pro black",
    "monochrome", "drift", "reflection", "solar", "color ", "colour",
    "ventura", "monterey", "imac", "macbook", "pro display", "swatch",
    "mesh", "ribbon", "geometric", "silhouette", "small", "preview_icon",
)

SCENIC_SONOMA_HINTS = (
    "horizon", "evening", "clouds", "river", "above", "vineyard", "hills",
)

# Priority order of iconic scenic macOS version landscapes (real nature photography only)
PREFERRED_SCENIC_TARGETS = [
    ("big sur",     "Big Sur"),
    ("catalina",    "Catalina"),
    ("mojave",      "Mojave"),
    ("high sierra", "High Sierra"),
    ("sierra",      "Sierra"),
    ("el capitan",  "El Capitan"),
    ("yosemite",    "Yosemite"),
    ("the lake",    "The Lake"),
    ("the cliffs",  "The Cliffs"),
    ("dome",        "Dome"),
    ("peak",        "Peak"),
]

SCENIC_VERSION_MATCHERS = [
    ("golden gate", "golden gate"),
    ("goldengate",  "golden gate"),
    ("tahoe",       "tahoe"),
    ("sequoia",     "sequoia"),
    ("sonoma",      "sonoma"),
    ("big sur",     "big sur"),
    ("bigsur",      "big sur"),
    ("catalina",    "catalina"),
    ("mojave",      "mojave"),
    ("high sierra", "high sierra"),
    ("sierra",      "sierra"),
    ("el capitan",  "el capitan"),
    ("yosemite",    "yosemite"),
    ("mavericks",   "mavericks"),
]


def is_scenic_name(text: str) -> bool:
    low = text.lower().replace("_", " ").replace("-", " ")
    for tok in REJECT_TOKENS:
        if tok in low:
            return False
    # Bare "Sonoma" / "Sonoma Light" / "Sonoma Dark" is an abstract wave; scenic Sonoma is Horizon/Evening/Clouds/River/Above.
    if "sonoma" in low and not any(h in low for h in SCENIC_SONOMA_HINTS):
        return False
    return True


def classify_scenic_version(text: str) -> str:
    low = text.lower().replace("_", " ").replace("-", " ")
    if not is_scenic_name(low):
        return ""
    for pat, key in SCENIC_VERSION_MATCHERS:
        if pat in low:
            return key
    return ""


def detect_macos_proxy() -> str:
    for env_key in ("HTTPS_PROXY", "https_proxy", "ALL_PROXY", "all_proxy", "HTTP_PROXY", "http_proxy"):
        val = os.environ.get(env_key, "").strip()
        if val:
            return val
    try:
        out = subprocess.check_output(["scutil", "--proxy"], text=True, stderr=subprocess.DEVNULL)
    except Exception:
        return ""

    def g(k: str) -> str:
        m = re.search(r"\b" + k + r"\s*:\s*(\S+)", out)
        return m.group(1) if m else ""

    if g("HTTPSEnable") == "1" and g("HTTPSProxy") and g("HTTPSPort"):
        return "http://" + g("HTTPSProxy") + ":" + g("HTTPSPort")
    if g("HTTPEnable") == "1" and g("HTTPProxy") and g("HTTPPort"):
        return "http://" + g("HTTPProxy") + ":" + g("HTTPPort")
    if g("SOCKSEnable") == "1" and g("SOCKSProxy") and g("SOCKSPort"):
        return "socks5h://" + g("SOCKSProxy") + ":" + g("SOCKSPort")
    return ""


def count_local_scenic_versions() -> set:
    found = set()
    valid_img_exts = {".heic", ".heif", ".jpg", ".jpeg", ".png", ".tif", ".tiff"}
    scan_dirs = [
        CACHE_DIR,
        pathlib.Path("/System/Library/Desktop Pictures"),
        pathlib.Path("/System/Library/Wallpapers"),
        pathlib.Path("/System/Library/AssetsV2/com_apple_MobileAsset_DesktopPicture"),
        pathlib.Path.home() / "Library/Application Support/com.apple.mobileAssetDesktop",
        pathlib.Path("/Library/Desktop Pictures"),
    ]
    for root in scan_dirs:
        if not root.exists():
            continue
        for dirpath, _, filenames in os.walk(root):
            dp_low = dirpath.lower()
            if "/.thumbnails" in dp_low or "/thumbnails" in dp_low or "solid colors" in dp_low:
                continue
            for fn in filenames:
                p = pathlib.Path(dirpath) / fn
                ext = p.suffix.lower()
                if ext not in valid_img_exts and ext != ".mov":
                    continue
                if ext == ".mov":
                    try:
                        if p.stat().st_size < 5 * 1024 * 1024:
                            continue
                    except OSError:
                        continue
                ver = classify_scenic_version(str(p))
                if ver:
                    found.add(ver)

    # Also inspect downloaded 4K Aerial .movs via entries.json
    idle_dir = pathlib.Path("/Library/Application Support/com.apple.idleassetsd/Customer")
    entries_path = idle_dir / "entries.json"
    mov_dir = idle_dir / "4KSDR240FPS"
    if entries_path.is_file() and mov_dir.is_dir():
        try:
            data = json.loads(entries_path.read_text(encoding="utf-8"))
            for asset in data.get("assets", []):
                aid = asset.get("id", "")
                label = asset.get("accessibilityLabel", "") or ""
                if not aid or not label:
                    continue
                mov = mov_dir / f"{aid}.mov"
                if mov.is_file() and mov.stat().st_size >= 5 * 1024 * 1024:
                    ver = classify_scenic_version(label)
                    if ver:
                        found.add(ver)
        except Exception:
            pass
    return found


def load_madesktop_name_map() -> dict:
    """Map mobileAssetID -> display filename from /System/Library/Desktop Pictures/*.madesktop."""
    mapping = {}
    dp_root = pathlib.Path("/System/Library/Desktop Pictures")
    if not dp_root.is_dir():
        return mapping
    for p in dp_root.glob("*.madesktop"):
        try:
            with p.open("rb") as f:
                pl = plistlib.load(f)
            aid = pl.get("mobileAssetID") or pl.get("DesktopPictureID")
            if isinstance(aid, str) and aid:
                mapping[aid.lower()] = p.stem
        except Exception:
            continue
    return mapping


def curl_download(url: str, dest: pathlib.Path, proxy: str) -> bool:
    cmd = [
        "/usr/bin/curl", "-fsSL",
        "--connect-timeout", "15",
        "--max-time", "180",
        "-o", str(dest),
    ]
    if proxy:
        cmd.extend(["-x", proxy])
    cmd.append(url)
    r = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
    if r.returncode != 0:
        print(f"    (skip: download failed: {r.stderr.strip()[:120]})", file=sys.stderr)
        return False
    return dest.is_file() and dest.stat().st_size > 100_000


def fetch_from_mobile_asset_xml(already_found: set, target_total: int, proxy: str) -> int:
    xml_path = pathlib.Path(
        "/System/Library/AssetsV2/com_apple_MobileAsset_DesktopPicture/com_apple_MobileAsset_DesktopPicture.xml"
    )
    if not xml_path.is_file():
        return 0
    try:
        with xml_path.open("rb") as f:
            catalog = plistlib.load(f)
    except Exception as e:
        print(f"==> Could not read Apple MobileAsset wallpaper catalog: {e}", file=sys.stderr)
        return 0

    assets = catalog.get("Assets") or []
    if not isinstance(assets, list):
        return 0

    name_map = load_madesktop_name_map()
    by_target = {}

    for item in assets:
        if not isinstance(item, dict):
            continue
        dp_id = str(item.get("DesktopPictureID") or "")
        base_url = str(item.get("__BaseURL") or "")
        rel_path = str(item.get("__RelativePath") or "")
        if not dp_id or not base_url or not rel_path:
            continue
        friendly = name_map.get(dp_id.lower(), dp_id)
        if not is_scenic_name(friendly) or not is_scenic_name(dp_id):
            continue

        friendly_low = friendly.lower().replace("_", " ").replace("-", " ")
        dp_low = dp_id.lower().replace("_", " ").replace("-", " ")
        for key, canonical_name in PREFERRED_SCENIC_TARGETS:
            # Prefer exact match ("Big Sur" over "Big Sur Beach"), avoid partial collisions like "sierra" matching "high sierra"
            if key == "sierra" and "high sierra" in (friendly_low + " " + dp_low):
                continue
            matched = (
                friendly_low == key
                or dp_low == key
                or friendly_low.startswith(key + " ")
                or dp_low.startswith(key + " ")
            )
            if matched:
                score = 10 if (friendly_low == key or dp_low == key) else 5
                url = base_url.rstrip("/") + "/" + rel_path.lstrip("/")
                prev = by_target.get(key)
                if prev is None or score > prev[0]:
                    by_target[key] = (score, canonical_name, url)

    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    fetched = 0
    for key, canonical_name in PREFERRED_SCENIC_TARGETS:
        if len(already_found) + fetched >= target_total:
            break
        if key in already_found:
            continue
        entry = by_target.get(key)
        if not entry:
            continue
        _, name, url = entry
        print(f"==> Caching official Apple scenic wallpaper: macOS {name} ...")
        with tempfile.TemporaryDirectory(prefix="gmt_wp_") as td:
            zip_tmp = pathlib.Path(td) / "asset.zip"
            if not curl_download(url, zip_tmp, proxy):
                continue
            try:
                with zipfile.ZipFile(zip_tmp, "r") as zf:
                    members = [
                        m for m in zf.namelist()
                        if "assetdata/" in m.lower()
                        and pathlib.Path(m).suffix.lower() in {".heic", ".heif", ".jpg", ".jpeg", ".png"}
                        and "thumbnail" not in m.lower()
                    ]
                    if not members:
                        continue
                    # Pick the largest full-res image inside AssetData
                    members.sort(key=lambda m: zf.getinfo(m).file_size, reverse=True)
                    best = members[0]
                    ext = pathlib.Path(best).suffix.lower() or ".heic"
                    out_file = CACHE_DIR / f"{name}{ext}"
                    tmp_out = CACHE_DIR / f".{name}{ext}.tmp"
                    with zf.open(best, "r") as src, tmp_out.open("wb") as dst:
                        shutil.copyfileobj(src, dst)
                    tmp_out.replace(out_file)
                    print(f"    saved -> {out_file}")
                    fetched += 1
                    already_found.add(key)
            except Exception as e:
                print(f"    (skip: extract failed: {e})", file=sys.stderr)
    return fetched


def fetch_from_idleassets_entries(already_found: set, target_total: int, proxy: str) -> int:
    entries_path = pathlib.Path("/Library/Application Support/com.apple.idleassetsd/Customer/entries.json")
    if not entries_path.is_file():
        return 0
    try:
        data = json.loads(entries_path.read_text(encoding="utf-8"))
    except Exception:
        return 0

    assets = data.get("assets") or []
    aerial_targets = [
        ("golden gate", "Golden Gate"),
        ("tahoe",       "Tahoe"),
        ("sequoia",     "Sequoia Sunrise"),
        ("sonoma",      "Sonoma Horizon"),
        ("yosemite",    "Yosemite"),
        ("big sur",     "Big Sur"),
    ]
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    fetched = 0
    for ver_key, out_name in aerial_targets:
        if len(already_found) + fetched >= target_total:
            break
        if ver_key in already_found:
            continue
        for asset in assets:
            label = str(asset.get("accessibilityLabel") or "")
            if classify_scenic_version(label) != ver_key:
                continue
            preview_url = str(asset.get("previewImage") or "")
            if not preview_url.startswith("http"):
                continue
            ext = pathlib.Path(preview_url.split("?")[0]).suffix.lower()
            if ext not in {".heic", ".heif", ".jpg", ".jpeg", ".png"}:
                ext = ".jpg"
            out_file = CACHE_DIR / f"{out_name}{ext}"
            tmp_out = CACHE_DIR / f".{out_name}{ext}.tmp"
            print(f"==> Caching official Apple scenic aerial still: {label} ...")
            if curl_download(preview_url, tmp_out, proxy):
                tmp_out.replace(out_file)
                print(f"    saved -> {out_file}")
                fetched += 1
                already_found.add(ver_key)
                break
    return fetched


def main() -> int:
    ap = argparse.ArgumentParser(description="Cache official Apple scenic macOS version wallpapers if needed.")
    ap.add_argument("--min-versions", type=int, default=3, help="Minimum distinct scenic macOS versions desired locally.")
    ap.add_argument("--force", action="store_true", help="Force fetching up to 4 classic scenic macOS versions even if some already exist.")
    args = ap.parse_args()

    found = count_local_scenic_versions()
    target = max(args.min_versions, 4 if args.force else args.min_versions)
    if not args.force and len(found) >= args.min_versions:
        print(f"==> Found {len(found)} scenic macOS version wallpaper(s) locally ({', '.join(sorted(found))}); skipping download.")
        return 0

    proxy = detect_macos_proxy()
    if proxy:
        print(f"==> Fetching missing official Apple scenic macOS wallpapers via proxy {proxy} ...")
    else:
        print("==> Fetching missing official Apple scenic macOS wallpapers from Apple's local MobileAsset catalog ...")

    n1 = fetch_from_mobile_asset_xml(found, target, proxy)
    n2 = 0
    if len(found) < args.min_versions:
        n2 = fetch_from_idleassets_entries(found, args.min_versions, proxy)

    if n1 + n2 == 0 and len(found) < args.min_versions:
        print(
            "==> Tip: Only "
            f"{len(found)} scenic macOS wallpaper(s) found locally. You can download more in "
            "System Settings -> Wallpaper (e.g. Sequoia Sunrise, Sonoma Horizon, Big Sur, Catalina, Mojave) "
            "or pass --wallpapers \"path1,path2,path3\"."
        )
    return 0


if __name__ == "__main__":
    sys.exit(main())
