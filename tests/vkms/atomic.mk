# Take a two-output card that another program left with a color table and a
# cursor, and give it back with every property as it was.
# make -f Makefile -f tests/vkms/atomic.mk vkms-atomic [VKMS_LEGACY=1]
.PHONY: vkms-atomic
vkms-atomic: private VM_DIR = build/vkms-atomic$(VM_SUFFIX)
vkms-atomic: $(VM_SERVER) $(VM_CHECK) build/vkms-atomic$(VM_SUFFIX)/init
	$(VM_BASE)
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/vkms/vkms.ko.zst > $(VKMS_ROOT)/vkms.ko
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	$(VM_RUN) -- timeout -k 2 45 $(VM_QEMU) -m 640M -display none > $(VM_DIR)/console.log 2>&1
	tail -n 60 $(VM_DIR)/console.log
	grep -q '^LOPIX_ATOMIC_PASS' $(VM_DIR)/console.log
	grep -q ' control $(VM_WAY)' $(VM_DIR)/console.log

build/vkms-atomic$(VM_SUFFIX)/init: tests/vkms/atomic_guest.fsc tests/vkms/boot.fsc tests/vkms/crc.fsc tests/vkms/atomic.mk Makefile $(SOURCES)
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors $< -o $@
