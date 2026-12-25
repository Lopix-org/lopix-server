# Optional diskless scanout test. Use make -f Makefile -f tests/vkms/flip.mk vkms-flip
.PHONY: vkms-flip
vkms-flip: private VM_DIR = build/vkms-flip
vkms-flip: $(VM_SERVER) $(VM_CHECK) build/vkms-flip/init
	$(VM_BASE)
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/vkms/vkms.ko.zst > $(VKMS_ROOT)/vkms.ko
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	$(VM_RUN) -- timeout -k 2 45 $(VM_QEMU) -m 640M -display none > $(VM_DIR)/console.log 2>&1
	tail -n 25 $(VM_DIR)/console.log
	grep -q '^LOPIX_FLIP_PASS' $(VM_DIR)/console.log
	grep -q ' control $(VM_WAY)' $(VM_DIR)/console.log

build/vkms-flip/init: tests/vkms/flip.fsc tests/vkms/boot.fsc tests/vkms/crc.fsc tests/vkms/flip.mk Makefile
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors $< -o $@
