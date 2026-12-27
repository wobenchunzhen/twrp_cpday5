# TWRP 11 设备树 — Coolpad X60（CPDAY5）

[![Build TWRP boot image (CPDAY5)](https://github.com/wobenchunzhen/twrp_cpday5/actions/workflows/build-twrp.yml/badge.svg)](https://github.com/wobenchunzhen/twrp_cpday5/actions/workflows/build-twrp.yml)

酷派 X60（CPDAY5）的 **TWRP 3.7.0_11-0** 设备树 + GitHub Actions 云编译。
MediaTek MT6768/MT6769（k69v1_64）· Android 11 · A/B + Virtual A/B · **recovery-as-boot**（无独立 recovery 分区，TWRP 刷进 `boot_a`）。

## 当前状态

| 项目 | 状态 |
|---|---|
| 编译 | ✅ GitHub Actions 云编译通过（ubuntu-22.04 runner + ubuntu:20.04 容器，约 43 分钟） |
| 启动 | ✅ `fastboot flash boot_a boot.img` → `fastboot reboot recovery` → TWRP 3.7.0_11-0（slot a） |
| 触摸 | ✅ 正常（`mtk-tpd` / `mtk-kpd` / `ACCDET`；`TW_INPUT_BLACKLIST := "hbtp_vm"`） |
| 挂载 | ✅ `/system_root`、`/vendor`、`/product` 可挂载（super 逻辑分区） |
| adb | ✅ 正常（`adb shell` 为 root） |
| 亮度 | ✅ `/sys/class/leds/lcd-backlight/brightness`，max 255，默认 128 |
| 屏幕 | ✅ 720×1560 @320dpi，`portrait_hdpi` 主题；顶部挖孔处已做「隐藏刘海」处理（见下） |
| MTP | ✅ 可用（Windows 识别为便携设备 `CPDAY5`，可浏览 `/data/media/0`；启动日志那行 `E:[MTP] Failed to start usb driver!` 是首次打开 `/dev/mtp_usb` 冲突的假报警，0.8s 后自动重试成功） |
| data 解密 | ⛔ 未启用（`TW_INCLUDE_CRYPTO := false`，TWRP 里 data 不解密） |

## 下载 / 发布（GitHub Releases）

最新 Release：标签 **`cpday5-twrp-20261227`** —— 对应 Actions run [52094779095](https://github.com/wobenchunzhen/twrp_cpday5/actions/runs/52094779095)（2026-12-27）。

| 资产 | 说明 |
|---|---|
| `boot.img` | TWRP 3.7.0_11-0，33,554,432 B（32 MiB），sha256 `e70eb2ca2a50ab25c48c7b180d218b68664946246b9963a381b66a2ac3894789` |
| `boot.img.sha256` | 上面的 sha256 |

这一版相对上一版（run 52038007089）只改了一件事：**TWRP 在共享存储里的默认文件夹从 `/sdcard/TWRP` 挪到 `/sdcard/Download/TWRP`**（备份/恢复/安装包的默认路径都跟着走）。
已实测：刷进 `boot_a` → `fastboot reboot recovery` 进 TWRP → 挂载 super 里的 system/product/vendor 改文件 → 刷回 stock boot 正常开机（2026-12-27）。

```bash
fastboot flash boot_a boot.img
fastboot reboot recovery
```

> 只发布实测能开机的版本。skyward（不能开机）和没验证过的 recovery 一律不发 Release。

## 设备信息

| 项 | 值 |
|---|---|
| 型号 / 代号 | CPDAY5（酷派 X60），brand coolpad |
| SoC | MT6768 / MT6769（k69v1_64），8 核，kernel 4.14.186 |
| 内存 / 存储 | 6 GiB LPDDR4x / 256 GiB eMMC 5.1 |
| Android | 11（build `coolpad_CPDAY5_V1.0`） |
| 分区方案 | A/B + Virtual A/B，dynamic partitions（`super` 8 GiB，组 `main_a` = system/vendor/product） |
| 活动槽 | `_a`（`ro.boot.slot_suffix=_a`）；slot b 的 system_b 只是 VAB 快照占位 |
| 屏幕 | 6.52" 720×1560，90Hz，顶部正中挖孔（屏坐标 x≈360，y≈20..70 px） |
| 电池 | 4900 mAh |
| boot | header v2，page 2048，base `0x40000000`，kernel 预编译自 stock `boot_a`（`Image.gz` + `dtb.img`） |
| vendor_boot | 存在但 64 MiB 全 0，未使用（boot header v2 路线） |
| 缺失的分区 | 无 `recovery`、无 `persist`、无 `fbootlogo`（logo 只有 `logo` 一个 9 MiB 分区） |

## 仓库结构

```
device/coolpad/CPDAY5/
├── BoardConfig.mk            # 全部实测参数（boot header / 分区 / 屏幕 / TWRP 开关）
├── AndroidProducts.mk
├── device.mk · twrp_CPDAY5.mk
├── recovery.fstab            # CPDAY5 实际分区
├── prebuilt/
│   ├── Image.gz              # 从 stock boot_a.bin 提取（sha256 fa65db2e…）
│   └── dtb.img               # 从 stock boot_a.bin 提取
└── recovery/root/            # 同平台参考（CPDAY3）的 MTK HAL / init rc / avb 公钥
ci/
├── build.sh                  # 云编译脚本：拉源码 → 打补丁 → lunch → mka bootimage → 校验
└── local_manifest.xml        # 把本设备树挂进 repo sync
.github/workflows/build-twrp.yml   # push main / 手动触发，产物 artifact: twrp-cpday5-boot
```

## 云编译（GitHub Actions）

- 触发：push 到 `main`，或 Actions 页手动 `Run workflow`（workflow_dispatch）
- `ubuntu-22.04` runner，构建在 `ubuntu:20.04` 容器里（镜像先拉 ECR Public，失败回退 Docker Hub，各重试 3 次）
- 流程（`ci/build.sh`）：
  1. `repo init -u minimal-manifest-twrp/platform_manifest_twrp_aosp -b twrp-11 --depth=1` + `repo sync`
  2. 拷 `device/coolpad/CPDAY5` 进源码树
  3. 打两份补丁（见下面「踩坑」）
  4. `lunch twrp_CPDAY5-eng` → `mka bootimage`
  5. 产物补零到 32 MiB，生成 `boot.img.sha256`，并校验 header v2 / cmdline 含 `droi.magic` 且不含 `twrpfastboot=1`
- 产物：Actions run 页的 artifact **`twrp-cpday5-boot`**（`boot.img` + `boot.img.sha256`，留 30 天）

## 本地编译（Ubuntu 20.04/22.04）

```bash
mkdir twrp-11 && cd twrp-11
repo init --depth=1 -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp.git -b twrp-11
repo sync -j$(nproc) --force-sync
cp -a <本仓库>/device/coolpad/CPDAY5 device/coolpad/CPDAY5

# 补丁 1：vendor/twrp/config/BoardConfigTWRP.mk
#   给无条件追加 twrpfastboot=1 的两行包上 ifneq ($(TW_NO_FASTBOOT_BOOT),true) ... endif
# 补丁 2：bootable/recovery/gui/theme/portrait_hdpi/ui.xml（挖孔屏，5 处替换）
#   直接照抄 ci/build.sh 里的 python 片段即可

source build/envsetup.sh
lunch twrp_CPDAY5-eng
mka bootimage        # 产物 out/target/product/CPDAY5/boot.img（recovery-as-boot，32 MiB）
```

## 刷入 / 回退

```bash
# 前提：bootloader 已解锁（BROM seccfg unlock）；vbmeta 已关闭校验（只刷主 vbmeta）
fastboot --disable-verity --disable-verification flash vbmeta vbmeta_a.bin
fastboot flash boot_a boot.img
fastboot reboot recovery
```

- **只动 `boot_a`**，`boot_b` 保持 stock；进 fastboot 用 `adb reboot bootloader`
- **回退**：`fastboot flash boot_a boot_a_stock.bin`（原始镜像务必先备份）。**不要用 `fastboot set_active b`** 当回退——本机是 VAB，b 槽只是快照占位
- 变砖兜底：BROM（mtkclient）刷回全分区备份
- 往 `boot_a` 刷 TWRP 会顶掉 Magisk 的 patched boot；要 root 需在 TWRP 或修补后再刷回（或之后按 GSI 流程处理）

## 关键配置 / 踩坑记录

1. **`twrpfastboot=1` 必须门控**：TWRP 11 在 `BOARD_USES_RECOVERY_AS_BOOT := true` 时会无条件往 cmdline 塞 `twrpfastboot=1`，破坏正常开机。在 `BoardConfigTWRP.mk` 里用 `TW_NO_FASTBOOT_BOOT := true` 包住（`ci/build.sh` 自动打）。
2. **绝不能加 `androidboot.selinux=permissive`**：stock 内核去掉了 `security_setenforce(false)`，加 permissive 会在 init 阶段 fatal reboot。
3. **cmdline 的 `droi.magic` 各机不同**，必须从本机 stock boot header 抄：`bootopt=64S3,32N2,64N2 ro.verified.status=verified droi.magic=26F0E19A8E08DB6B060003967FC0B0E9`（`buildvariant` 由构建系统自动追加，不要手写）。
4. **boot header v2 + 预编译 kernel/dtb**：`TARGET_FORCE_PREBUILT_KERNEL := true`，`BOARD_MKBOOTIMG_ARGS += --dtb $(TARGET_PREBUILT_DTB)`，`BOARD_INCLUDE_DTB_IN_BOOTIMG :=` 留空。
5. **super 组名** 是 `main_a`（AOSP 的 A/B 组带 `_a` 后缀）：`BOARD_SUPER_PARTITION_GROUPS := main_a` + `BOARD_MAIN_A_SIZE` / `BOARD_MAIN_A_LIST`。
6. **亮度 max 是 255**（CPDAY3 是 2047，不能照抄）：`TW_MAX_BRIGHTNESS := 255`，`TW_DEFAULT_BRIGHTNESS := 128`。
7. **挖孔屏「隐藏刘海」主题改动**（`ci/build.sh` 里对 `portrait_hdpi/ui.xml` 的 5 处替换，实测缩放 x×0.6667 / y×0.8125）：
   - `status_height` 72 → **96**：顶部色条加高到 ≈78 px，完整盖住挖孔（孔在屏 y 20..70）
   - `<fill color="#00000030">` → **`#000000`**：色条改纯黑，挖孔与黑条融为一体
   - `status_centeralign_header_y` 15 → **92**：状态栏文字（CPU 温度 / 时间 / 电量）整体下沉到黑条下面
   - `row3_header_y` 90 → **128**、`row4_header_y` 168 → **184**：页头标题/副标题下移让位
   - `header_height` 不动（256），下面所有菜单布局不受影响
8. **主题内 `TW_STATUS_ICONS_ALIGN := center`** 让状态栏文字走 `status_centeralign_header_y`；如要改回原样，把上述 5 个值还原即可。
9. **`fb2png` 截图会错位**：fb0 的 `stride` 是 2944（720×4 补齐到 736），不是 2880；要截图得自己按 stride 解码 `/dev/graphics/fb0`。
10. **默认文件夹 `/sdcard/TWRP` → `/sdcard/Download/TWRP`**（`ci/build.sh` 自动打，2026-12-27）：
    - `variables.h` 的 `TW_RECOVERY_NAME` 改成 `"Download/TWRP"`（默认文件夹 = `"/" + TW_RECOVERY_NAME`）
    - `partitionmanager.cpp` / `gui/action.cpp` 里两处写死的 `"/TWRP"` 字面量一起改成 `"/Download/TWRP"`
    - 嵌套目录不能用单层 `mkdir`，改成 `TWFunc::Recursive_Mkdir(...)`（`data.cpp` 的 mkdir 也改成递归，否则 `Download` 不存在时会失败）

## 已知限制 / 待办

- [x] MTP 可用（沿用的 `init.recovery.usb.rc` 里 `mtp.gs0` 走 /dev/mtp_usb 节点）
- [ ] FBE 解密未做（`TW_INCLUDE_CRYPTO := false`）——本阶段只求能启动 / 能挂 super / 能备份
- [ ] 后续接 GSI（阶段 4）：刷 GSI 前需把 `boot_a` 换回 stock `boot_a.bin`（或按 GSI 要求处理）

## 参考与致谢

- `rtyutechstudio/android_device_coolpad_CPDAY3-twrp`（同品牌 CPDAY3，recovery-as-boot 的 TWRP 11 实践与 HAL）
- `liweep/twrp-p80pro`（同 MT6768 k69v1_64 的 boot 镜像参数）
- `idkreally001/twrp_infinix_X689C`（MT6768 A11 VAB 配法）
- 源码：`minimal-manifest-twrp/platform_manifest_twrp_aosp`（分支 `twrp-11`）

> 本仓库为个人移植记录，按现状提供，无任何担保；刷机有风险，请自行备份。
