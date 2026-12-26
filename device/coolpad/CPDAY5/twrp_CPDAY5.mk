DEVICE_PATH := device/coolpad/CPDAY5

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/base.mk)
$(call inherit-product, vendor/twrp/config/common.mk)
$(call inherit-product, $(DEVICE_PATH)/device.mk)

PRODUCT_DEVICE := CPDAY5
PRODUCT_NAME := twrp_CPDAY5
PRODUCT_BRAND := coolpad
PRODUCT_MODEL := CPDAY5
PRODUCT_MANUFACTURER := coolpad
PRODUCT_RELEASE_NAME := CPDAY5

PRODUCT_USE_DYNAMIC_PARTITIONS := true
PRODUCT_SHIPPING_API_LEVEL := 30
