# TWRP 11 board config — Coolpad CPDAY5 (酷派 X60, MT6768/MT6769, k69v1_64)
# 骨架按 CPDAY3 TWRP 树 + droi p80pro (k69v1_64) 树移植，参数待 BROM 备份 boot_a 后最终确认。
DEVICE_PATH := device/coolpad/CPDAY5

# For building with minimal manifest
ALLOW_MISSING_DEPENDENCIES := true
BUILD_BROKEN_DUP_RULES := true
BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES := true

# Architecture
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-2a
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := generic
TARGET_CPU_VARIANT_RUNTIME := cortex-a75

TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv8-2a
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi
TARGET_2ND_CPU_VARIANT := generic
TARGET_2ND_CPU_VARIANT_RUNTIME := cortex-a55

TARGET_BOARD_PLATFORM := mt6768
TARGET_BOOTLOADER_BOARD_NAME := mt6768
BOARD_USES_MTK_HARDWARE := true
TARGET_NO_BOOTLOADER := true
PLATFORM_VERSION := 11.0.0
PLATFORM_SECURITY_PATCH := 2025-01-01
VENDOR_SECURITY_PATCH := $(PLATFORM_SECURITY_PATCH)
TARGET_OTA_ASSERT_DEVICE := CPDAY5,CPDAY5_MT6768

# A/B + virtual A/B (dynamic partitions)
AB_OTA_UPDATER := true
AB_OTA_PARTITIONS := boot dtbo vendor_boot vbmeta vbmeta_system vbmeta_vendor system vendor product
BOARD_USES_RECOVERY_AS_BOOT := true
TARGET_NO_RECOVERY := true
TW_NO_FASTBOOT_BOOT := true

# ---------------------------------------------------------------
# boot 参数已按 stock boot_a.bin (C:\X60_Backup\raw\boot_a.bin) header v2 实测核对：
#   header_version=2, page_size=2048, kernel_size=9860563 (Image.gz), dtb_size=101500
#   kernel_addr=0x40080000, ramdisk_addr=0x47c80000, tags/dtb_addr=0x4bc80000
#   （boot_a 32MiB；vendor_boot_a 64MiB 全 0，未使用）
# ---------------------------------------------------------------
BOARD_BOOT_HEADER_VERSION := 2
BOARD_KERNEL_BASE := 0x40000000
BOARD_KERNEL_PAGESIZE := 2048
BOARD_KERNEL_OFFSET := 0x00080000
BOARD_RAMDISK_OFFSET := 0x07c80000
BOARD_KERNEL_TAGS_OFFSET := 0x0bc80000
BOARD_DTB_OFFSET := 0x0bc80000
BOARD_KERNEL_CMDLINE := bootopt=64S3,32N2,64N2 ro.verified.status=verified droi.magic=26F0E19A8E08DB6B060003967FC0B0E9
# NOTE: stock cmdline 末尾的 buildvariant=user 不写进这里——build 系统会自动追加
#       buildvariant=$(TARGET_BUILD_VARIANT)（CPDAY3 / p80pro 参考树同样没写）。
# NOTE: 千万不要加 androidboot.selinux=permissive —— CPDAY3 实测 stock 内核去掉
#       security_setenforce(false) 会在 init 阶段 fatal reboot（SELinux 必须保持 enforcing）。

BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOT_HEADER_VERSION)
BOARD_MKBOOTIMG_ARGS += --base $(BOARD_KERNEL_BASE)
BOARD_MKBOOTIMG_ARGS += --kernel_offset $(BOARD_KERNEL_OFFSET)
BOARD_MKBOOTIMG_ARGS += --ramdisk_offset $(BOARD_RAMDISK_OFFSET)
BOARD_MKBOOTIMG_ARGS += --tags_offset $(BOARD_KERNEL_TAGS_OFFSET)
BOARD_MKBOOTIMG_ARGS += --dtb_offset $(BOARD_DTB_OFFSET)

# Kernel - prebuilt（从 stock boot_a.bin 提取：prebuilt/Image.gz + prebuilt/dtb.img）
TARGET_FORCE_PREBUILT_KERNEL := true
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/Image.gz
TARGET_PREBUILT_DTB := $(DEVICE_PATH)/prebuilt/dtb.img
BOARD_MKBOOTIMG_ARGS += --dtb $(TARGET_PREBUILT_DTB)
BOARD_INCLUDE_DTB_IN_BOOTIMG :=
BOARD_KERNEL_IMAGE_NAME := Image.gz

# Partitions
BOARD_FLASH_BLOCK_SIZE := 131072
BOARD_BOOTIMAGE_PARTITION_SIZE := 33554432
BOARD_DTBOIMG_PARTITION_SIZE := 8388608
BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE := 67108864
BOARD_SUPER_PARTITION_SIZE := 8589934592
BOARD_SUPER_PARTITION_GROUPS := main_a
BOARD_MAIN_A_SIZE := 8587837440
BOARD_MAIN_A_LIST := system vendor product
BOARD_USES_METADATA_PARTITION := true
BOARD_ROOT_EXTRA_FOLDERS += metadata

# Filesystem
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_USES_MKE2FS := true
BOARD_SUPPRESS_SECURE_ERASE := true
BOARD_HAS_LARGE_FILESYSTEM := true

# Recovery / TWRP
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery.fstab
TARGET_RECOVERY_PIXEL_FORMAT := "RGBX_8888"
TARGET_RECOVERY_DEVICE_DIRS += $(DEVICE_PATH)
TARGET_COPY_OUT_VENDOR := vendor
TARGET_COPY_OUT_PRODUCT := product

# Display: 720x1560, 320dpi (ro.sf.lcd_density=320)
TARGET_SCREEN_WIDTH := 720
TARGET_SCREEN_HEIGHT := 1560
TARGET_SCREEN_DENSITY := 320
TW_THEME := portrait_hdpi
TW_BRIGHTNESS_PATH := "/sys/class/leds/lcd-backlight/brightness"
# 实测（Magisk root，2026-12-26 22:47）：/sys/class/leds/lcd-backlight/max_brightness = 255
# （CPDAY3 是 2047，本机不是）→ max 255，默认取一半 128
TW_MAX_BRIGHTNESS := 255
TW_DEFAULT_BRIGHTNESS := 128
TW_DEFAULT_LANGUAGE := zh_CN
TW_EXTRA_LANGUAGES := true
TW_INPUT_BLACKLIST := "hbtp_vm"

# 状态栏：720x1560 屏顶部正中有挖孔（屏坐标 x≈360、y≈20..70，theme 单位 25..86）。
# 方案（用户 23:07 要求）：不挪时钟；顶部做成一条纯黑宔住挖孔（“隐藏刘海”），
# 整个状态栏文字下沉到黑条下面。ui.xml 里的具体数值在 ci/build.sh 里改（status_height 72->96、
# status_centeralign_header_y 15->92、row3_header_y 90->128、row4_header_y 168->184）；
# logo 图标则在 ui.xml 里两处 placement 的 y 0->46（可见圆心落到标题+版本文字块中心，离状态栏 6px）。
TW_STATUS_ICONS_ALIGN := center

TW_INCLUDE_LOGICAL := true
TW_INCLUDE_REPACKTOOLS := true
TW_INCLUDE_RESETPROP := true
TW_INCLUDE_LIBRESETPROP := true
TW_INCLUDE_FB2PNG := true
TW_EXCLUDE_TWRPAPP := true
TW_USE_NEW_MINADBD := true
TW_INCLUDE_FASTBOOTD := true
TW_HAS_MTP := true
TW_NO_SCREEN_BLANK := true
TW_NO_SCREEN_TIMEOUT := true
RECOVERY_SDCARD_ON_DATA := true
TW_USE_TOOLBOX := true
# 照 CPDAY3 的 proven 配置：用设备树自带的 init.recovery.usb.rc（不装 TWRP 默认那个），并启用 logcat/logd 方便 TWRP 出问题时抓日志
TW_EXCLUDE_DEFAULT_USB_INIT := true
TWRP_INCLUDE_LOGCAT := true
TARGET_USES_LOGD := true

# 不做 FBE 解密（阶段 1 目标：能启动 / 能挂 super / 能 sideload / 能备份 boot）
TW_INCLUDE_CRYPTO := false
TW_INCLUDE_CRYPTO_FBE := false

# AVB（TWRP 构建自身不签 AVB；刷入前用 vbmeta disable-verity/verification）
BOARD_AVB_ENABLE := false
