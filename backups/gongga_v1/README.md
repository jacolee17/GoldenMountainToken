# Mount Gongga (v1 Backup)

本目录完整备份了在切换为真实二层山东坡山型前的 **原版贡嘎雪山（v1）** 资产与矢量轮廓（来源提交：`d55a4a9`）：

- `gongga_golden.png` / `gongga_cold.png` / `gongga_void.png` / `gongga_ridge.png`：原版 4 层 `768×768 RGBA` 实景素材
- `gongga_meta.json`：原版 `peaks_meta.json` 中的 `"gongga"` 顶点元数据（`peakTopNormalized: 0.2891`）
- `gongga_profile_backup.swift`：原版 `Sources/MountainPeakGeometry.swift` 中的 `gonggaProfile` 矢量山脊定义

如需恢复原版贡嘎，只需将 4 张 PNG 覆写回 `Resources/`，并将 `peaks_meta.json` 与 `MountainPeakGeometry.swift` 中对应段落替换即可。
