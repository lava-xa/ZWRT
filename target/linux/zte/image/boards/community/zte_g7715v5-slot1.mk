# SPDX-License-Identifier: GPL-2.0-only
# Experimental. Keep the default G7715V5 target and all of its IDs separate.
# 32 MiB UBI = 256 PEBs. Budget 48 for metadata/bad blocks and leave at
# least 48 LEBs for the overlay. At 2 KiB/page each LEB is 124 KiB.
define Build/zte-slot1-check-root
	@test -s "$(IMAGE_ROOTFS)" && \
		[ "$$(stat -c%s "$(IMAGE_ROOTFS)")" -le $$((160 * 126976)) ] || { \
			echo "Slot 1 requires a non-empty SquashFS of at most 160 LEBs (19.375 MiB)" >&2; \
			exit 1; \
		}
endef

define Device/zte_g7715v5-slot1
  $(Device/zte_g7715v5)
  DEVICE_VARIANT := OEM slot 1 only (experimental)
  DEVICE_DTS := zx279133-zte-g7715v5-slot1 zx279133-zte-g7715v5-slot1-ram
  KERNEL_INITRAMFS = kernel-bin | gzip | fit gzip $$(KDIR)/image-$$(lastword $$(DEVICE_DTS)).dtb with-initrd
  SUPPORTED_DEVICES := zte,g7715v5-slot1
  BOARD_NAME := zte_g7715v5-slot1
  IMAGE/sysupgrade.bin := zte-slot1-check-root | sysupgrade-tar | append-metadata
endef
TARGET_DEVICES += zte_g7715v5-slot1
