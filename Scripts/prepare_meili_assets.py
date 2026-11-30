#!/usr/bin/env python3
"""
Extracts pixel-aligned RGBA layers from the clean Meili Snow Mountain alpenglow photo:
  - meili_golden.png : full golden alpenglow snow mountain (transparent sky)
  - meili_cold.png   : cold shadowed unlit snow mountain (for upper unlit portion)
  - meili_void.png   : deep midnight obsidian silhouette (for 0% empty state)
  - meili_ridge.png  : crisp moonlight-silver mountain ridge outline
Also writes meili_meta.json with exact peakTopNormalized for precise 0..100% fill mapping.
"""
import json
import os
import sys
from collections import deque
import numpy as np
from PIL import Image, ImageFilter

SRC = sys.argv[1]
OUT_DIR = sys.argv[2]
SIZE = 768

os.makedirs(OUT_DIR, exist_ok=True)
img = Image.open(SRC).convert("RGB").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
arr = np.asarray(img, dtype=np.float32)

r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

# Sky detection: clear alpine blue sky has strong B dominance over R and sits connected to top edge
# Measure sky signature from top 20 rows
sky_sample = arr[:20, :, :].reshape(-1, 3)
sky_mean = sky_sample.mean(axis=0)
# Color distance & blue dominance score
blue_dom = b - np.maximum(r, g * 0.85)
dist_sky = np.sqrt(((arr - sky_mean) ** 2).sum(axis=2))

# Flood fill from top edge through clear sky pixels (handles smooth sky gradient cleanly)
is_sky_candidate = (blue_dom > 18.0) & (r < 115.0) & (b > 75.0) & (dist_sky < 125.0)

sky_mask = np.zeros((SIZE, SIZE), dtype=bool)
q = deque()
for x in range(SIZE):
    if is_sky_candidate[0, x]:
        sky_mask[0, x] = True
        q.append((0, x))

while q:
    y, x = q.popleft()
    for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
        if 0 <= ny < SIZE and 0 <= nx < SIZE and not sky_mask[ny, nx] and is_sky_candidate[ny, nx]:
            sky_mask[ny, nx] = True
            q.append((ny, nx))

# Ensure no tiny holes inside mountain: fill any column below the lowest sky pixel?
# Actually flood-fill from top already guarantees mountain interior stays solid!
mountain_bin = (~sky_mask).astype(np.uint8) * 255

# Smooth 1px anti-aliased edge on alpha mask (shrink by 0.5px to kill any blue sky fringe)
mask_img = Image.fromarray(mountain_bin, mode="L")
eroded = mask_img.filter(ImageFilter.MinFilter(3))
soft_alpha = eroded.filter(ImageFilter.GaussianBlur(radius=0.85))
alpha_f = np.asarray(soft_alpha, dtype=np.float32) / 255.0

# Measure exact summit peak Y
ys, _ = np.where(alpha_f > 0.5)
peak_top_y = float(ys.min()) / float(SIZE)
print(f"Extracted mountain mask: peak_top_y={peak_top_y:.4f} (px={ys.min()}/{SIZE})")

# 1. meili_golden.png (slight warm alpenglow richness boost + subtle blue fringe suppression on edge)
golden = arr.copy()
golden[:, :, 0] = np.clip(golden[:, :, 0] * 1.07 + 4.0, 0, 255)
golden[:, :, 1] = np.clip(golden[:, :, 1] * 1.01, 0, 255)
golden[:, :, 2] = np.clip(golden[:, :, 2] * 0.90, 0, 255)
rgba_golden = np.dstack([golden, alpha_f * 255.0]).astype(np.uint8)
Image.fromarray(rgba_golden, mode="RGBA").save(os.path.join(OUT_DIR, "meili_golden.png"))

# 2. meili_cold.png (unlit high-altitude cold blue-grey snow & rock above the sunlight line)
luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
cold_r = np.clip(luma * 0.52 + 12.0, 0, 255)
cold_g = np.clip(luma * 0.62 + 18.0, 0, 255)
cold_b = np.clip(luma * 0.80 + 30.0, 0, 255)
rgba_cold = np.dstack([cold_r, cold_g, cold_b, alpha_f * 255.0]).astype(np.uint8)
Image.fromarray(rgba_cold, mode="RGBA").save(os.path.join(OUT_DIR, "meili_cold.png"))

# 3. meili_void.png (deep obsidian hollowed mountain silhouette at 0%)
void_rgb = np.zeros_like(arr)
void_rgb[:, :, 0] = 6.0
void_rgb[:, :, 1] = 8.0
void_rgb[:, :, 2] = 14.0
rgba_void = np.dstack([void_rgb, alpha_f * 255.0]).astype(np.uint8)
Image.fromarray(rgba_void, mode="RGBA").save(os.path.join(OUT_DIR, "meili_void.png"))

# 4. meili_ridge.png (crisp icy moonlight ridge contour strictly along the upper mountain silhouette)
dilated = mask_img.filter(ImageFilter.MaxFilter(5))
inner = mask_img.filter(ImageFilter.MinFilter(3))
edge_raw = np.clip(np.asarray(dilated, dtype=np.float32) - np.asarray(inner, dtype=np.float32), 0, 255)
# Only keep top sky-facing ridge (suppress bottom/left/right image frame border)
edge_raw[-8:, :] = 0
edge_raw[:, :3] = 0
edge_raw[:, -3:] = 0
edge_img = Image.fromarray(edge_raw.astype(np.uint8), mode="L").filter(ImageFilter.GaussianBlur(radius=0.8))
edge_a = np.clip(np.asarray(edge_img, dtype=np.float32) * 1.45, 0, 255)

ridge_rgba = np.zeros((SIZE, SIZE, 4), dtype=np.uint8)
ridge_rgba[:, :, 0] = 175
ridge_rgba[:, :, 1] = 212
ridge_rgba[:, :, 2] = 248
ridge_rgba[:, :, 3] = edge_a.astype(np.uint8)
Image.fromarray(ridge_rgba, mode="RGBA").save(os.path.join(OUT_DIR, "meili_ridge.png"))

meta = {"peakTopNormalized": round(peak_top_y, 4), "size": SIZE}
with open(os.path.join(OUT_DIR, "meili_meta.json"), "w", encoding="utf-8") as f:
    json.dump(meta, f, indent=2)
print("Saved Meili RGBA assets to", OUT_DIR)
