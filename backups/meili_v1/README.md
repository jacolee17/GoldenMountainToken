# Meili Snow Mountain (v1 Backup)

本目录完整备份了在按真实卡瓦格博山型重构前的 **原版梅里雪山（v1）** 资产与矢量轮廓（来源提交：`e73406b`）：

- `meili_golden.png` / `meili_cold.png` / `meili_void.png` / `meili_ridge.png`：原版 4 层 `768×768 RGBA` 实景素材
- `meili_meta.json`：原版 `peaks_meta.json` 中的 `"meili"` 顶点元数据（`peakTopNormalized: 0.3464`）
- `meili_profile_backup.swift`：原版 `Sources/MountainPeakGeometry.swift` 中的 `meiliProfile` 矢量山脊定义

如需恢复原版梅里，只需将 4 张 PNG 覆写回 `Resources/`，并将 `peaks_meta.json` 与 `MountainPeakGeometry.swift` 中对应段落替换即可。
