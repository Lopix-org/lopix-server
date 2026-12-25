# Three virtual outputs at once, and a fourth monitor with too few CRTCs for it.
# make -f Makefile -f tests/vkms/triple.mk vkms-triple [VKMS_LEGACY=1]
.PHONY: vkms-triple
vkms-triple: private VM_DIR = build/vkms-triple$(VM_SUFFIX)
vkms-triple: private VM_CHECK = /usr/bin/xrandr
vkms-triple: $(VM_SERVER) build/vkms-triple$(VM_SUFFIX)/init
	$(VM_BASE)
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/vkms/vkms.ko.zst > $(VKMS_ROOT)/vkms.ko
	mv $(VKMS_ROOT)/bin/lopix-display-check $(VKMS_ROOT)/bin/xrandr
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	$(VM_RUN) -- timeout -k 2 75 $(VM_QEMU) -m 640M -display none > $(VM_DIR)/console.log 2>&1 || { tail -n 40 $(VM_DIR)/console.log; exit 1; }
	tail -n 45 $(VM_DIR)/console.log
	grep -q '^LOPIX_TRIPLE_PASS' $(VM_DIR)/console.log
	grep -q ' control $(VM_WAY)' $(VM_DIR)/console.log

build/vkms-triple$(VM_SUFFIX)/init: tests/vkms/triple.fsc tests/vkms/boot.fsc tests/vkms/timing.fsc tests/present_live.fsc tests/vkms/modeswitch.fsc tests/vkms/link.fsc tests/vkms/crc.fsc tests/vkms/color.fsc tests/process_stats.fsc tests/vkms/triple.mk Makefile $(FLAGS_USED)
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors $< -o $@
