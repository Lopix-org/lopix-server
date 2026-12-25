# make -f Makefile -f tests/vkms/timeline.mk vkms-timeline
.PHONY: vkms-timeline
vkms-timeline: private VM_DIR = build/vkms-timeline
vkms-timeline: build/vkms-timeline/init
	@test -e $(VKMS_MODULES)/vmlinuz && test -x $(VKMS_QEMU)
	rm -rf $(VKMS_ROOT)
	mkdir -p $(addprefix $(VKMS_ROOT)/,dev proc sys tmp usr/lib)
	ln -s usr/lib $(VKMS_ROOT)/lib64
	ln -s usr/lib $(VKMS_ROOT)/lib
	cp $< $(VKMS_ROOT)/init
	touch $(VKMS_ROOT)/lopix-vkms-initramfs
	ldd $< | awk '$$2 == "=>" && $$3 ~ /^\// {print $$3}' | sort -u | xargs -r cp -L -t $(VKMS_ROOT)/usr/lib/
	zstd -dc $(VKMS_MODULES)/kernel/drivers/virtio/virtio_dma_buf.ko.zst > $(VKMS_ROOT)/virtio_dma_buf.ko
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/virtio/virtio-gpu.ko.zst > $(VKMS_ROOT)/virtio-gpu.ko
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	$(VM_RUN) -- timeout -k 2 30 $(VM_QEMU) -m 640M -display none -device virtio-gpu-pci > $(VM_DIR)/console.log 2>&1
	tail -n 20 $(VM_DIR)/console.log
	grep -q '^LOPIX_TIMELINE_PASS' $(VM_DIR)/console.log

build/vkms-timeline/init: tests/vkms/timeline_guest.fsc tests/vkms/boot.fsc tests/vkms/timeline.mk Makefile $(SOURCES)
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors $< -o $@
