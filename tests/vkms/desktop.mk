# What a frame of the desktop costs up to the monitor, with the unchanged window
# manager and compositor in the virgl guest, once with each renderer:
#   make -j2 virgl-desktop LOPIX_WM=PATH LOPIX_COMPOSITE=PATH
# And what a full-screen program costs, alone and on the desktop. DIRECT= gives the
# server one more option, such as --no-direct-scanout:
#   make -j2 virgl-games LOPIX_WM=PATH LOPIX_COMPOSITE=PATH
# TWO=1 adds a second monitor of 1024x768 at 60 Hz, where a window paints all the time. The
# program is on the first one then, which has 1280x800 at 75 Hz.
.PHONY: virgl-games virgl-games-gles virgl-games-cpu
.PHONY: virgl-desktop virgl-desktop-gles virgl-desktop-cpu
ifeq ($(TWO),1)
GAMES_CARD = xres=1280,yres=800,max_outputs=2
GAMES_KERNEL = -append "console=ttyS0 panic=-1 loglevel=4 video=Virtual-2:1024x768@60e drm.edid_firmware=Virtual-2:small.bin"
else
GAMES_CARD = xres=1024,yres=768
endif
LOPIX_WM ?= ../lopix-desktop/build/lopix-wm
virgl-desktop: virgl-desktop-gles virgl-desktop-cpu
virgl-games: virgl-games-gles virgl-games-cpu
DESKTOP_GUESTS = virgl-desktop-gles virgl-desktop-cpu virgl-games-gles virgl-games-cpu
$(DESKTOP_GUESTS): private VM_USR = --ro-bind /usr /usr
ifneq ($(VKMS_TOOLS),)
$(DESKTOP_GUESTS): private VM_USR = --overlay-src /usr --overlay-src "$(VKMS_TOOLS)/usr" --ro-overlay /usr
endif
$(DESKTOP_GUESTS): private VM_DIR = build/$@
$(DESKTOP_GUESTS): private VM_EXTRA_LIBS = $(VIRGL_LIBS) $(GLES_LIBS) "$(LOPIX_WM)" "$(LOPIX_COMPOSITE)" build/test-paint_cost /usr/bin/glxgears /usr/bin/xrandr
$(DESKTOP_GUESTS): $(VM_SERVER) $(VM_CHECK) build/virgl-desktop/init build/test-paint_cost build/test-virtual_monitor
	@test -x "$(LOPIX_WM)" -a -x "$(LOPIX_COMPOSITE)" || { echo "virgl-desktop needs LOPIX_WM= and LOPIX_COMPOSITE="; exit 2; }
	mkdir -p $(VM_DIR) && cp build/virgl-desktop/init $(VM_DIR)/init
	$(VM_BASE)
	mkdir -p $(VKMS_ROOT)/usr/lib/dri $(VKMS_ROOT)/usr/lib/gbm $(VKMS_ROOT)/usr/share/glvnd/egl_vendor.d $(VKMS_ROOT)/usr/share/X11
	cp -L /usr/lib/gbm/dri_gbm.so $(VKMS_ROOT)/usr/lib/gbm/
	cp -L /usr/lib/dri/virtio_gpu_dri.so $(VKMS_ROOT)/usr/lib/dri/
	cp -L /usr/lib/libGLX_mesa.so.0 /usr/lib/libEGL_mesa.so.0 $(GLES_LIBS) $(VKMS_ROOT)/usr/lib/
	cp /usr/share/glvnd/egl_vendor.d/50_mesa.json $(VKMS_ROOT)/usr/share/glvnd/egl_vendor.d/
	cp -rL /usr/share/X11/xkb /usr/share/X11/locale $(VKMS_ROOT)/usr/share/X11/
	cp "$(LOPIX_WM)" $(VKMS_ROOT)/bin/lopix-wm
	cp "$(LOPIX_COMPOSITE)" $(VKMS_ROOT)/bin/lopix-composite
	cp /usr/bin/glxgears /usr/bin/xrandr $(VKMS_ROOT)/bin/
	cp build/test-paint_cost $(VKMS_ROOT)/bin/paint-cost
	echo "v2 backdrop=basic shadow=18 shadow_alpha=115 fade_ms=0 move_ms=0 blur=10 reduced_motion=0" > $(VKMS_ROOT)/profile
	$(if $(filter %-cpu,$@),touch $(VKMS_ROOT)/cpu)
	$(if $(filter virgl-games%,$@),touch $(VKMS_ROOT)/games && printf %s "$(DIRECT)" > $(VKMS_ROOT)/flags)
	$(if $(filter 1,$(TWO)),touch $(VKMS_ROOT)/two)
	zstd -dc $(VKMS_MODULES)/kernel/drivers/virtio/virtio_dma_buf.ko.zst > $(VKMS_ROOT)/virtio_dma_buf.ko
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/virtio/virtio-gpu.ko.zst > $(VKMS_ROOT)/virtio-gpu.ko
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	$(VIRGL_RUN) /usr/bin/timeout -k 2 60 $(VM_QEMU) -smp 2 -m $(VIRGL_RAM) $(GAMES_KERNEL) \
	  -display sdl,gl=on -device virtio-gpu-gl-pci,$(GAMES_CARD) > $(VM_DIR)/console.log 2>&1 || { tail -n 35 $(VM_DIR)/console.log; exit 1; }
	grep '^Guest desktop\|^Guest scene\|^Guest game\|^T ' $(VM_DIR)/console.log
	grep -q '^LOPIX_DESKTOP_PASS' $(VM_DIR)/console.log

build/virgl-desktop/init: tests/vkms/desktop_guest.fsc tests/vkms/virtio.fsc tests/vkms/boot.fsc tests/process_stats.fsc tests/dri3_live.fsc tests/vkms/desktop.mk Makefile $(FLAGS_USED)
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors $< -o $@
