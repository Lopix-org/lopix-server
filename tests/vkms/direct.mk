# make -f Makefile -f tests/vkms/direct.mk vkms-direct
.PHONY: vkms-direct
vkms-direct: private VM_DIR = build/vkms-direct
vkms-direct: build/vkms-direct/init
	@test -e $(VKMS_MODULES)/vmlinuz && test -x $(VKMS_QEMU)
	rm -rf $(VKMS_ROOT)
	mkdir -p $(addprefix $(VKMS_ROOT)/,dev proc sys tmp usr/lib)
	ln -s usr/lib $(VKMS_ROOT)/lib64
	ln -s usr/lib $(VKMS_ROOT)/lib
	cp $< $(VKMS_ROOT)/init
	touch $(VKMS_ROOT)/lopix-vkms-initramfs
	ldd $< | awk '$$2 == "=>" && $$3 ~ /^\// {print $$3}' | sort -u | xargs -r cp -L -t $(VKMS_ROOT)/usr/lib/
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/vkms/vkms.ko.zst > $(VKMS_ROOT)/vkms.ko
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	$(VM_RUN) -- timeout -k 2 30 $(VM_QEMU) -m 640M -display none > $(VM_DIR)/console.log 2>&1
	tail -n 30 $(VM_DIR)/console.log
	grep -q '^LOPIX_DIRECT_PASS' $(VM_DIR)/console.log

build/vkms-direct/init: tests/vkms/direct_guest.fsc tests/vkms/boot.fsc tests/vkms/crc.fsc tests/vkms/direct.mk Makefile $(SOURCES)
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors $< -o $@
