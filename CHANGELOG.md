# Changelog

## v1.0.0 — 2026-12-13

- 重新整理发布：版本号从 `v1.0.0` 起重置，Git 历史压缩为单次初始提交。
- 撤销独立 PowerHAL 模块，PowerHAL 修复只随主模块发布；补丁生成脚本保留在 `tools/patch_powerhal.py`。
- RRM 补丁点：`rrmGenerateRRMEnabledCapIE`（`0x149014`）与 `rrmFillRrmCapa`（`0x149048`）两处，Beacon Measurement 能力位 `0x7b → 0x0b`；同时回退 `0x14764c` 的 Table 旁路。
- 保留 802.11k Neighbor Report、普通漫游扫描；不再进入 RRM 触发的全信道扫描。
- WLAN 驱动 SHA256 `d7d0373a...`；`customize.sh` / `service.sh` / `apply_wlan.sh` 使用对应哈希。
- 保留 PowerHAL `sleep(3600)` 修复，修正 `mtkScnHanler` 线程无 sleep 空转。
- 两个文件都通过 `post-fs-data` 阶段 bind mount 替换，不改分区，重启或卸载即还原。
- 补齐 `LICENSE`：脚本与工具为 GPL-3.0-or-later，各代码文件带 SPDX 头；原厂二进制不随本许可证授权。
- 例外：`module.prop` 的 `description` 是管理界面里给人看的文案，保留中文；其余代码文件仍为英文。
