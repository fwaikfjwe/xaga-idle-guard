# Xaga Idle Guard

xaga（Redmi Note 11T Pro / MT6895）的待机功耗修复模块。RRM 与 PowerHAL 两个修复放在同一个仓库里维护，最终以 `xaga-idle-guard` 一个模块发布（模块 id 与仓库目录同名）。

## 当前版本

- 模块版本：`v1.0.0` / `versionCode=10000`
- 适用：xaga / Hyper3 `v1.2_Final_Hyper3` / Android 15 / 内核 `5.10.226`
- 两个文件都通过 `post-fs-data` 阶段 bind mount 替换，不改分区，重启或卸载即还原。

## 两个修复

### 1. PowerHAL 空转修复

修正 `libpowerhal.so` 里 `mtkScnHanler` 线程无 sleep 空转（一核满载）：把轮询调用改成 `sleep(3600)`，线程变为每小时醒一次。其他提频线程不受影响。

### 2. WLAN RRM Scan Guard

在 `rrmGenerateRRMEnabledCapIE`（vaddr `0x149014` / 文件偏移 `0x14a014`）和 `rrmFillRrmCapa`（vaddr `0x149048` / 文件偏移 `0x14a048`）把 RM Enabled Capabilities 的 Beacon Measurement 能力位从 `0x7b` 改成 `0x0b`，只关闭 Beacon Measurement 能力：

- 保留 802.11k、Neighbor Report、普通漫游扫描；
- AP 通常不再发 Beacon Measurement Request；若 AP 无视能力位仍然发来，本版本没有旁路兜底，会按原厂路径处理，可能重新出现全信道扫描；
- 正常情况下不再出现 RRM 触发的 `rrmFillScanMsg` / `aisFsmRunEventScanDone` 增长。

早期试验版曾在 `rrmDoBeaconMeasurement`（`0x14764c`）里跳过 Table 收集；v1.0.0 已回退该旁路，只保留能力位修改，行为回到“声明不支持、AP 不再请求”这一条路径。

## 仓库结构

```text
module/       最终合并模块（PowerHAL + WLAN RRM）
tools/        辅助脚本
build.sh      构建脚本
dist/         构建产物输出（zip 不纳入 git）
```

独立 PowerHAL 模块已撤销，PowerHAL 修复只随 `xaga-idle-guard` 主模块发布。

## 为什么是 post-fs-data

本机 `init.wlan_drv.rc` 的加载条件是：

```text
on property:vendor.connsys.driver.ready=yes
  insmod /vendor/lib/modules/${ro.vendor.wlan.chrdev}.ko
  insmod /vendor/lib/modules/wlan_drv_${ro.vendor.wlan.gen}.ko
```

`vendor.connsys.driver.ready=yes` 由 `wmt_loader` 在 `conninfra_loader` 启动后设置；本机 `ro.boottime.conninfra_loader` 约 10.23s，晚于 `post-fs-data`。因此 initrc 服务在 `post-fs-data` 做 bind mount，能赶在 `insmod` 之前。

## 文件

- `module/system/vendor/lib64/libpowerhal.so`：补丁版，SHA256 `c8b95090d514859a22e02110e2c1b26053ed0fd21db78ff8304d6d474ffa8b29`
- `module/files/wlan_drv_gen4m_6895.ko`：补丁版，SHA256 `d7d0373a9cebf5befbc086290fbbf3ba176cc0e7b8a0519d2e767d4b8f2f7404`
- `module/initrc/xaga-idle-guard.rc`：`post-fs-data` 启动 `bin/apply.sh`
- `module/bin/apply_powerhal.sh`、`module/bin/apply_wlan.sh`：两个独立 bind mount
- `module/service.sh`：开机后只核对，不重启服务、不 `rmmod`

## 构建与产物

```sh
./build.sh
```

构建产物统一放在 `dist/`，只保留最近 2 个 `xaga-idle-guard-*.zip`；项目根目录不再放 zip。`dist/*.zip` 不进 git。

## 安装

如果设备上装过已撤销的独立 PowerHAL 模块（`xaga-idle-guard-powerhal`），先卸载并重启，再安装本模块。主模块不依赖它。

```sh
ksud module install dist/xaga-idle-guard-YYYYMMDD-HHMM.zip
```

安装后重启一次。`customize.sh` 会校验：

- `ro.product.device=xaga`
- `/vendor/lib64/libpowerhal.so` 是原厂或已补丁版本
- `/vendor_dlkm/lib/modules/wlan_drv_gen4m_6895.ko` 是原厂或已补丁版本
- 模块内两个文件哈希正确

任何一项不匹配都会 abort，不会盲目套旧偏移。

## 验证

```sh
cat /data/adb/modules/xaga-idle-guard/apply.log
sha256sum /vendor/lib64/libpowerhal.so
sha256sum /vendor_dlkm/lib/modules/wlan_drv_gen4m_6895.ko
lsmod | grep wlan_drv_gen4m_6895
```

发布版只写关键行：失败、警告和每次开机的 `done rc=`。要看到每一步（`start` / `bind ok` / 各文件状态），把 `module/config.sh` 的 `DEBUG_LOG` 改成 `1` 再重启，用完改回 `0`。

PowerHAL 运行层：

```sh
pid=$(ps -A -o PID,NAME | awk '/mtkpower@1.0-service/ {print $1; exit}')
sha256sum /proc/$pid/root/vendor/lib64/libpowerhal.so
```

WLAN 行为层：

```sh
dmesg | grep -E 'RM Request From|rrmFillScanMsg|Beacon Table Mode|aisFsmRunEventScanDone'
```

补丁后，`rrmFillScanMsg` 和 RRM 触发的全信道扫描正常情况下不应再增长；`RM Request From` 仍可能出现，因为 Neighbor Report 等 11k 能力保留。`aisFsmRunEventScanDone` 也会被正常 AIS 扫描推高，不能单独当作 RRM 回来的判据，判断 RRM 主要看 `RM Request From` 和 `rrmFillScanMsg`。若 AP 无视能力位，扫描仍会回来。

`dmesg` 是环形缓冲，WLAN 日志量大时早期记录会被冲掉；先看 `dmesg | head -1` 的时间戳是否覆盖到开机。若 `rrmFillScanMsg` 仍增长：先看 `apply.log` 里有没有 `WLAN ... already loaded` 警告（有就是 bind mount 没赶上 `insmod`）；没有该警告则说明 AP 无视能力位，扫描是按原厂路径正常发生的。

## 回滚

- 临时关闭 WLAN 部分：把 `module/config.sh` 的 `ENABLE_WLAN` 改成 `0`，重启。
- 临时关闭 PowerHAL 部分：把 `module/config.sh` 的 `ENABLE_POWERHAL` 改成 `0`，重启。
- 完全卸载：在 SukiSU 中卸载模块并重启；bind mount 只存在于当次开机，重启后恢复原厂文件。
- vendor OTA 后原厂 ko 哈希变化，`customize.sh` 会拒绝安装；不要强行套用旧补丁。

## 风险

- 关闭 Beacon Measurement 能力后，依赖 beacon report 的 AP 侧 steering 会变弱；11k 能力、Neighbor Report、普通漫游扫描仍保留。
- 如果 mesh 只靠 Beacon Request 做漫游决策，手机可能更“黏”在当前节点；这是用部分 RRM 体验换待机。
- PowerHAL 的 `sleep(3600)` 会让“前台应用 FPS 场景”的状态通知少一条，其他 hint 不受影响。
- 如果未来 ROM 把 WLAN 驱动改成 `early-init` 加载，`post-fs-data` 会太晚，本模块的 WLAN 部分不会生效，需要改走 `rmmod/insmod` 或更早挂载。

## 实测记录

- 原始故障：夜间约 70% → 58%（约 -12%），历史整夜约 4023 次 Abort。
- v1.0.0 模块后：主睡眠 4h48m 约 82% → 79%（约 -3%）。
- 详细数据与 AP 侧对照保存在本地调研记录中，不随代码仓发布。

## 许可证

- 本仓库的脚本、补丁工具与文档：**GPL-3.0-or-later**，全文见 `LICENSE`；每个代码文件头带 `SPDX-License-Identifier: GPL-3.0-or-later`。
- `module/system/vendor/lib64/libpowerhal.so`、`module/files/wlan_drv_gen4m_6895.ko` 是从原厂 vendor 分区按固定偏移打补丁得到的二进制，版权归原厂（MediaTek / Xiaomi）所有，不在本仓库的 GPL 授权范围内；这里只提供可复现补丁过程的记录，`LICENSE` 不改变这些二进制的归属。
