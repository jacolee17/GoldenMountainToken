# Assets 目录说明

运行 `./scripts/sync_assets.sh` 后，会自动把仓库根目录 `../Resources/` 下的：
- `peaks_meta.json`
- 11 座名峰 × 10 张对齐 RGBA PNG（共 110 张，约 65MB）

同步到 `app/src/main/assets/peaks/`（这些副本已被 `pico-spatial/.gitignore` 忽略，避免仓库重复存储 65MB 二进制）。
