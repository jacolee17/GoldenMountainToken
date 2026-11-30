#!/usr/bin/env python3
"""
Extracts razor-sharp, hole-free pixel-aligned RGBA layers for all 5 famous snow mountains:
  - <peak>_golden.png : full golden alpenglow snow mountain (transparent sky)
  - <peak>_cold.png   : cold shadowed unlit snow mountain (for upper unlit portion)
  - <peak>_void.png   : deep midnight obsidian silhouette (for 0% empty state)
  - <peak>_ridge.png  : single razor-sharp moonlight-silver mountain ridge outline
Guarantees ZERO internal holes and ZERO double ridge lines via monotonic column-solid fill!
"""
import json
import os
import sys
from collections import deque
import numpy as np
from PIL import Image, ImageFilter

def process_peak(peak_id: str, src_path: str, out_dir: str, size: int = 768) -> dict:
    os.makedirs(out_dir, exist_ok=True)
    img = Image.open(src_path).convert("RGB").resize((size, size), Image.Resampling.LANCZOS)
    arr = np.asarray(img, dtype=np.float32)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    # Sample clean top sapphire sky band (top 16 rows)
    sky_sample = arr[:16, :, :].reshape(-1, 3)
    sky_mean = sky_sample.mean(axis=0)
    # Pure alpine blue sky has high (B - R), low R, and stays close to top-sky hue
    blue_vs_red = b - r
    blue_vs_green = b - g
    dist_sky = np.sqrt(((arr - sky_mean) ** 2).sum(axis=2))

    # Strict sapphire sky classifier: rejects white/pale-blue snow (high R) & dark rock (low B)
    is_sky_candidate = (blue_vs_red > 32.0) & (blue_vs_green > 12.0) & (r < 92.0) & (b > 72.0) & (dist_sky < 110.0)

    # Connected flood-fill strictly from top row (y = 0)
    sky_mask = np.zeros((size, size), dtype=bool)
    q = deque()
    for x in range(size):
        if is_sky_candidate[0, x]:
            sky_mask[0, x] = True
            q.append((0, x))

    while q:
        y, x = q.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < size and 0 <= nx < size and not sky_mask[ny, nx] and is_sky_candidate[ny, nx]:
                sky_mask[ny, nx] = True
                q.append((ny, nx))

    # Column-wise monotonic solid fill: for each column x, find the FIRST non-sky pixel from top;
    # everything at or below that ridge height is 100% SOLID mountain (zero holes, single ridge!).
    ridge_y = np.zeros(size, dtype=np.int32)
    mountain_solid = np.zeros((size, size), dtype=np.uint8)
    for x in range(size):
        non_sky = np.where(~sky_mask[:, x])[0]
        ry = int(non_sky[0]) if len(non_sky) > 0 else size - 1
        ridge_y[x] = ry
        mountain_solid[ry:, x] = 255

    # Smooth 1px anti-aliased alpha edge (slightly inset 1px to eliminate any blue sky fringe)
    mask_img = Image.fromarray(mountain_solid)
    eroded = mask_img.filter(ImageFilter.MinFilter(3))
    soft_alpha = eroded.filter(ImageFilter.GaussianBlur(radius=0.85))
    alpha_f = np.asarray(soft_alpha, dtype=np.float32) / 255.0

    peak_top_y = float(ridge_y.min()) / float(size)
    print(f"[{peak_id}] peak_top_y={peak_top_y:.4f} (px={int(ridge_y.min())}/{size})")

    # 1. Golden alpenglow cutout
    golden = arr.copy()
    golden[:, :, 0] = np.clip(golden[:, :, 0] * 1.07 + 4.0, 0, 255)
    golden[:, :, 1] = np.clip(golden[:, :, 1] * 1.01, 0, 255)
    golden[:, :, 2] = np.clip(golden[:, :, 2] * 0.90, 0, 255)
    Image.fromarray(np.dstack([golden, alpha_f * 255.0]).astype(np.uint8)).save(os.path.join(out_dir, f"{peak_id}_golden.png"))

    # 2. Cold unlit snow cutout
    luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    cold = np.dstack([
        np.clip(luma * 0.52 + 12.0, 0, 255),
        np.clip(luma * 0.62 + 18.0, 0, 255),
        np.clip(luma * 0.80 + 30.0, 0, 255),
        alpha_f * 255.0
    ]).astype(np.uint8)
    Image.fromarray(cold).save(os.path.join(out_dir, f"{peak_id}_cold.png"))

    # 3. Obsidian void silhouette
    void_rgba = np.zeros((size, size, 4), dtype=np.uint8)
    void_rgba[:, :, 0] = 6
    void_rgba[:, :, 1] = 8
    void_rgba[:, :, 2] = 14
    void_rgba[:, :, 3] = (alpha_f * 255.0).astype(np.uint8)
    Image.fromarray(void_rgba).save(os.path.join(out_dir, f"{peak_id}_void.png"))

    # 4. Single razor-sharp continuous moonlight ridge outline strictly along ridge_y[x]
    dilated = mask_img.filter(ImageFilter.MaxFilter(5))
    inner = mask_img.filter(ImageFilter.MinFilter(3))
    edge_raw = np.clip(np.asarray(dilated, dtype=np.float32) - np.asarray(inner, dtype=np.float32), 0, 255)
    edge_raw[-8:, :] = 0
    edge_raw[:, :3] = 0
    edge_raw[:, -3:] = 0
    edge_img = Image.fromarray(edge_raw.astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius=0.75))
    edge_a = np.clip(np.asarray(edge_img, dtype=np.float32) * 1.45, 0, 255)
    ridge_rgba = np.zeros((size, size, 4), dtype=np.uint8)
    ridge_rgba[:, :, 0] = 180
    ridge_rgba[:, :, 1] = 216
    ridge_rgba[:, :, 2] = 250
    ridge_rgba[:, :, 3] = edge_a.astype(np.uint8)
    Image.fromarray(ridge_rgba).save(os.path.join(out_dir, f"{peak_id}_ridge.png"))

    return {"peakTopNormalized": round(peak_top_y, 4), "size": size}

if __name__ == "__main__":
    out_dir = sys.argv[1]
    meta_path = os.path.join(out_dir, "peaks_meta.json")
    meta = {}
    for arg in sys.argv[2:]:
        pid, path = arg.split("=", 1)
        meta[pid] = process_peak(pid, path, out_dir)
    with open(meta_path, "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=2, sort_keys=True)
    print("Updated", meta_path)
