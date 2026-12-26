# TWRP 11 移植骨架 — Coolpad CPDAY5（酷派 X60 / k69v1_64 / MT6768）

> 2026-12-26 准备稿。此机型社区**没有任何现成设备树**（GitHub 搜 CPDAY5 为 0 结果），
> 本目录按**同芯片/同平台/同品牌**的 3 个参考树拼装而成，所有"待确认"项等 BROM 全分区
> 备份拿到 `boot_a` / `vendor_boot_a` 后再填实。

## 1. 本机实况（ADB + fastboot 已读到的）

| 项 | 值 |
| --- | --- |
| 型号 / 代号 | CPDAY5（酷派 X60），brand coolpad |
| 平台 | mt6768（MT6769 族，k69v1_64），kernel 4.14.186 |
| Android | 11（RP1A.200720.011，build 2025-06-04） |
| 分区方案 | A/B + Virtual A/B，dynamic partitions（super 8 GiB） |
| 活动槽 | `_a`（`ro.boot.slot_suffix=_a`），slot b 只有 58MB 的 system_b 占位（VAB snapshot） |
| 逻辑分区 | `main_a` 组：product_a(188MB) → vendor_a(402MB) → system_a(3.84GB)；组名 main_a / main_b |
| 关键 KV | `ro.boot.force_normal_boot=1`（→ recovery-as-boot 体系）；`ro.boot.dtb_idx=0`；`ro.boot.avb_version=1.1` |
| 屏幕 | 720×1560，density 320 |
| 分区（by-name） | boot_a/b(32MB)、vendor_boot_a/b(64MB)、dtbo_a/b(8MB)、vbmeta*、super(8GB)、userdata(~224GB)、md_udc(23MB)、metadata、protect1/2、nvdata、nvcfg、nvram、proinfo、frp、misc、para、logo、expdb、flashinfo、seccfg、otp、boot_para、sec1、md1img_a/b、lk_a/b、tee_a/b、scp_a/b、sspm_a/b、spmfw_a/b、gz_a/b、preloader_raw_a/b（dm 设备） |
| **没有** | recovery 分区（无）、persist、modemst1/2、md1dsp、lk2、tee1(数字命名) |
| 显示/触摸 | 触摸 IC 未知；CPDAY3 树用 `TW_INPUT_BLACKLIST := "hbtp_vm"`（MTK 虚拟键），骨架保留，待真机试 |

## 2. 参考树

| 仓库 | 关系 | 可借鉴的要点 |
| --- | --- | --- |
| `rtyutechstudio/android_device_coolpad_CPDAY3-twrp` | 同品牌，MT6769V/CB，Android 11，recovery-as-boot，TWRP 11 已跑通 | ① `BOARD_USES_RECOVERY_AS_BOOT := true` + `TARGET_NO_RECOVERY := true`；② **TWRP 11 在 recovery-as-boot 下会无条件往 cmdline 塞 `twrpfastboot=1` 破坏正常开机** → 必须改 `vendor/twrp/config/BoardConfigTWRP.mk` 加 `TW_NO_FASTBOOT_BOOT` 门控；③ **绝不能加 `androidboot.selinux=permissive`**：stock 内核去掉了 `security_setenforce(false)`，init 会 fatal reboot；④ `recovery/root` 下的 MTK HAL 库（boot-hal 1.1、keymaster、vibrator 等）可直接复用（同平台）；⑤ 完整的 `recovery/root` 目录已复制进本骨架 |
| `liweep/twrp-p80pro` | droi P80Pro+ 山寨机，**MT6768 k69v1_64**，A/B+dynamic，TWRP 11 | 同 SoC 的 boot 镜像参数：header v2、base 0x40000000 + kernel_offset 0x80000（kernel 0x40080000）、ramdisk 0x47c80000、tags/dtb 0x4bc80000、page 2048、boot 分区 32MiB、cmdline `bootopt=64S3,32N2,64N2 ro.verified.status=verified droi.magic=…`；`TARGET_COPY_OUT_VENDOR := vendor` 防 recovery/root/vendor 冲突；`TW_BRIGHTNESS_PATH` 等 |
| `idkreally001/twrp_infinix_X689C` | Infinix HOT 10T，MT6768，Android 11，VAB+dynamic，recovery-as-boot | A11 VAB 下的 TWRP 配法：`AB_OTA_UPDATER := true`、`BOARD_USES_RECOVERY_AS_BOOT := true`、`BOARD_BUILD_SYSTEM_ROOT_IMAGE := false`、recovery.fstab 写法 |

## 3. 与参考机的主要差异（必须核对，不能照抄的地方）

1. **本机有 `vendor_boot_a/b`（64MB）**，而三个参考机都没有列它。
   - 先备份 `boot_a` 和 `vendor_boot_a` 用 `magiskboot unpack` 看：boot header 是 v2 还是 v3？
   - 若 boot 是 v3 且 recovery ramdisk 实际在 vendor_boot，则改为
     `BOARD_BOOT_HEADER_VERSION := 3` + `BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT := true`，
     产物按 `vendor_boot` 刷 —— 一切以 dump 出来的真实结构为准。
2. **super 组名是 `main_a` / `main_b`**（AOSP 对 A/B 的 main 组会自动加 _a/_b 后缀）。本骨架用 `BOARD_SUPER_PARTITION_GROUPS := main` + `BOARD_MAIN_SIZE`；若编译报组名找不到再按 CPDAY3 写法改成 `main_a` + `BOARD_MAIN_A_*`。
3. **cmdline**：stock 的 `droi.magic=` 值必须从 dump 的 boot header 里抄（CPDAY3 与 p80pro 的值各不相同，不能互用）。
4. **屏幕 720×1560**（CPDAY3 是 540×1200、p80pro 未知）。`TW_THEME := portrait_hdpi` 先试，花屏/偏移再调 `TARGET_RECOVERY_PIXEL_FORMAT` / 分辨率。
5. **slot b 是 VAB 快照占位**：不要拿 `--set-active=b` 当"回退"用（b 槽没完整 system/boot？boot_b 是实的分区 32MB，但 system_b 只有 58MB）。回退靠备份镜像刷回。

## 4. 拿到 BROM 备份后要做的 fill-in（TODO）

- [ ] `magiskboot unpack boot_backup.img` → 记下：header version、base、kernel/ramdisk/tags/dtb offsets、cmdline 原文、`dtb` 大小 → 填进 `BoardConfig.mk`。
- [ ] 把 unzip 出来的 `kernel`（通常 gzip 的 Image.gz）放 `prebuilt/kernel`；dtb 放 `prebuilt/dtb`。
- [ ] `magiskboot unpack vendor_boot_backup.img` → 确认 vendor_boot 里有没有 recovery ramdisk/是否 GKI 结构。
- [ ] 确认 `ro.boot.force_normal_boot` 语义（本机 =1 正常开机）和 `fastboot reboot recovery` 是否进 TWRP。
- [ ] 触摸：进 TWRP 后看触摸是否可用（事件设备/坐标），必要时调整 `TW_INPUT_BLACKLIST` 或加 `touch` 校准。
- [ ] 亮度路径验证：`/sys/class/leds/lcd-backlight/brightness` 在 CPDAY3 可用，本机若不在换 `/sys/devices/platform/leds-mt65xx/leds/lcd-backlight/brightness`。

## 5. 构建步骤（Ubuntu 20.04/22.04）

```bash
mkdir twrp-11 && cd twrp-11
repo init --depth=1 -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp.git -b twrp-11
repo sync -j$(nproc) --force-sync
cp -r <本目录>/device/coolpad/CPDAY5 device/coolpad/CPDAY5

# —— 一次性打补丁：TWRP 11 的 twrpfastboot=1 屏蔽（CPDAY3 经验，必须）——
# 编辑 vendor/twrp/config/BoardConfigTWRP.mk，把无条件追加 twrpfastboot=1 的块改成：
#   ifeq ($(BOARD_USES_RECOVERY_AS_BOOT),true)
#     ifneq ($(TW_NO_FASTBOOT_BOOT),true)
#       ifeq ($(BOARD_BOOT_HEADER_VERSION),3)
#         GENERIC_KERNEL_CMDLINE += twrpfastboot=1
#       else
#         INTERNAL_KERNEL_CMDLINE += twrpfastboot=1
#       endif
#     endif
#   endif

source build/envsetup.sh
lunch twrp_CPDAY5-eng
mka bootimage        # 产物 out/target/product/CPDAY5/boot.img （recovery-as-boot）
```

CI 代替本机编译：参考 `twrp-p80pro/.github/workflows/build-twrp.yml` + `ci/build.sh`（GitHub Actions，Ubuntu 20.04，repo sync 约 1–2h）。

## 6. 刷入前提与回退

- 先决：BROM 解锁（`seccfg unlock`）+ `fastboot --disable-verity --disable-verification flash vbmeta vbmeta_backup.img`（只刷主 vbmeta）。
- 刷：`fastboot flash boot_a twrp boot.img`（**只动 boot_a，保留 boot_b 的 stock boot**）。
- 回退：`fastboot flash boot_a boot_backup.img`；或 `fastboot set_active b`（仅当 b 槽可用时，本机 VAB 下慎用）。
- 变砖兜底：BROM/mtkclient 刷回备份。

## 7. 目录

```
device/coolpad/CPDAY5/
├── BoardConfig.mk        # 骨架（含待确认注释）
├── AndroidProducts.mk
├── device.mk / twrp_CPDAY5.mk
├── recovery.fstab        # 按 CPDAY5 实际分区写
└── recovery/root/        # 从 CPDAY3 树复制（同平台 HAL/init rc/avb 公钥）
    ├── init.recovery.mt6768.rc / init.recovery.usb.rc / ueventd.mt6768.rc
    ├── first_stage_ramdisk/fstab.mt6768（已按 CPDAY5 分区改写）
    └── system/etc/{recovery.fstab,twrp.flags,...}
```
