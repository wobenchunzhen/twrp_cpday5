DEVICE_PATH := device/coolpad/CPDAY5

# recovery/root 下的内容由 build 系统自动拷进 recovery ramdisk (recovery_root_private)，
# 不要再对同一路径加 PRODUCT_COPY_FILES（重复 rule 会报错，p80pro 树的经验）。
