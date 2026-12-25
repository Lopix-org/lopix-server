# Pictures of the screen on a KMS device with graphics memory, and a crash there:
#   make -f Makefile -f tests/vkms/picture.mk virgl-pictures
.PHONY: virgl-pictures
virgl-pictures: private VM_USR = --ro-bind /usr /usr
ifneq ($(VKMS_TOOLS),)
virgl-pictures: private VM_USR = --overlay-src /usr --overlay-src "$(VKMS_TOOLS)/usr" --ro-overlay /usr
endif
virgl-pictures: private VM_DIR = build/virgl-pictures
virgl-pictures: private VM_EXTRA_LIBS = $(VIRGL_LIBS) $(GLES_LIBS) build/test-picture_card_live /usr/bin/glxgears
virgl-pictures: $(VM_SERVER) $(VM_CHECK) build/virgl-pictures/init build/test-picture_card_live build/test-virtual_monitor
	$(VM_BASE)
	mkdir -p $(VKMS_ROOT)/usr/lib/dri $(VKMS_ROOT)/usr/lib/gbm $(VKMS_ROOT)/usr/share/glvnd/egl_vendor.d $(VKMS_ROOT)/usr/share/X11
	cp -L /usr/lib/gbm/dri_gbm.so $(VKMS_ROOT)/usr/lib/gbm/
	cp -L /usr/lib/dri/virtio_gpu_dri.so $(VKMS_ROOT)/usr/lib/dri/
	cp -L /usr/lib/libGLX_mesa.so.0 /usr/lib/libEGL_mesa.so.0 $(GLES_LIBS) $(VKMS_ROOT)/usr/lib/
	cp /usr/share/glvnd/egl_vendor.d/50_mesa.json $(VKMS_ROOT)/usr/share/glvnd/egl_vendor.d/
	cp -rL /usr/share/X11/xkb /usr/share/X11/locale $(VKMS_ROOT)/usr/share/X11/
	cp /usr/bin/glxgears $(VKMS_ROOT)/bin/
	cp build/test-picture_card_live $(VKMS_ROOT)/bin/picture-card
	zstd -dc $(VKMS_MODULES)/kernel/drivers/virtio/virtio_dma_buf.ko.zst > $(VKMS_ROOT)/virtio_dma_buf.ko
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/virtio/virtio-gpu.ko.zst > $(VKMS_ROOT)/virtio-gpu.ko
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	$(VIRGL_RUN) /usr/bin/timeout -k 2 100 $(VM_QEMU) -smp 2 -m $(VIRGL_RAM) \
	  -display sdl,gl=on -device virtio-gpu-gl-pci,xres=1024,yres=768 > $(VM_DIR)/console.log 2>&1 || { tail -n 35 $(VM_DIR)/console.log; exit 1; }
	grep '^Guest pi\|^Card pi\|^Guest co\|lopix-crash\|^LOPIX_M\|FAIL\|Tests' $(VM_DIR)/console.log
	grep -q '^LOPIX_PICTURES_PASS' $(VM_DIR)/console.log

build/test-picture_card_live: tests/card_pictures.fsc tests/picture_live.fsc tests/dri3_live.fsc tests/present_live.fsc
build/virgl-pictures/init: tests/vkms/picture_guest.fsc tests/vkms/virtio.fsc tests/vkms/boot.fsc tests/process_stats.fsc tests/dri3_live.fsc tests/vkms/picture.mk Makefile $(FLAGS_USED)
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors $< -o $@
