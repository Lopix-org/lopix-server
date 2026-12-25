# Two servers on two consoles, with a switch straight from one to the other, many
# times, on two monitors and on one. The kernel's checksums say what is shown.
# make -f Makefile -f tests/vkms/switch.mk vkms-switch [VKMS_LEGACY=1]
.PHONY: vkms-switch
vkms-switch: private VM_DIR = build/vkms-switch$(VM_SUFFIX)
vkms-switch: $(VM_SERVER) $(VM_CHECK) build/vkms-switch$(VM_SUFFIX)/init
	$(VM_BASE)
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/vkms/vkms.ko.zst > $(VKMS_ROOT)/vkms.ko
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	$(VM_RUN) -- timeout -k 2 110 $(VM_QEMU) -m 640M -display none > $(VM_DIR)/console.log 2>&1 || { tail -n 40 $(VM_DIR)/console.log; exit 1; }
	tail -n 40 $(VM_DIR)/console.log
	grep -q '^LOPIX_SWITCH_PASS' $(VM_DIR)/console.log
	test "$$(grep -c ' control $(VM_WAY)' $(VM_DIR)/console.log)" -ge 4

build/vkms-switch$(VM_SUFFIX)/init: tests/vkms/switch_guest.fsc tests/vkms/atomic_guest.fsc tests/vkms/boot.fsc tests/vkms/crc.fsc tests/vkms/switch.mk Makefile $(SOURCES)
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors $< -o $@
