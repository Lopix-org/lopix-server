XHOST_DIR = build/xhost
XHOST_ROOT = $(XHOST_DIR)/root
XHOST_TRACE ?= 0
XHOST_XORG_LIBS = /usr/lib/Xorg /usr/bin/xkbcomp \
	/usr/lib/xorg/modules/xlibre-25/drivers/modesetting_drv.so \
	/usr/lib/xorg/modules/xlibre-25/input/libinput_drv.so \
	/usr/lib/xorg/modules/xlibre-25/libexa.so \
	/usr/lib/xorg/modules/xlibre-25/libshadow.so \
	/usr/lib/xorg/modules/xlibre-25/libshadowfb.so \
	/usr/lib/xorg/modules/xlibre-25/libwfb.so

build/xhost/init: tests/vkms/xhost.fsc tests/vkms/boot.fsc tests/vkms/scroll.fsc tests/vkms/devices.fsc tests/guest_devices.fsc Makefile tests/vkms/xhost.mk | build
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors tests/vkms/xhost.fsc -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

# Opt-in diskless guest. The stock Xorg binary, modules and data are copied
# into its private initramfs and invoked only inside QEMU. The host keeps its
# own /dev, input devices, display sockets and desktop.
.PHONY: xhost
xhost: private VM_DIR = build/xhost
xhost: $(VM_SERVER) build/xhost/init
	@test -e $(VKMS_MODULES)/vmlinuz && test -x $(VKMS_QEMU)
	rm -rf $(XHOST_ROOT)
	mkdir -p $(addprefix $(XHOST_ROOT)/,bin dev proc sys run tmp usr/bin usr/lib usr/share etc)
	ln -s usr/lib $(XHOST_ROOT)/lib64
	ln -s usr/lib $(XHOST_ROOT)/lib
	chmod 1777 $(XHOST_ROOT)/tmp
	cp build/xhost/init $(XHOST_ROOT)/init
	touch $(XHOST_ROOT)/lopix-vkms-initramfs
ifeq ($(XHOST_TRACE),1)
	touch $(XHOST_ROOT)/check-xhost-trace
endif
	cp "$(VM_SERVER)" $(XHOST_ROOT)/bin/lopix-server
	cp $(VKMS_BIN)/busybox $(XHOST_ROOT)/bin/
	ln -s busybox $(XHOST_ROOT)/bin/sh
	cp /usr/bin/udevadm $(XHOST_ROOT)/bin/systemd-udevd
	cp -rL /usr/share/libinput $(XHOST_ROOT)/usr/share/
	mkdir -p $(XHOST_ROOT)/usr/lib/udev/rules.d
	cp /usr/lib/udev/rules.d/60-input-id.rules $(XHOST_ROOT)/usr/lib/udev/rules.d/
	cp /usr/bin/xkbcomp $(XHOST_ROOT)/usr/bin/xkbcomp
	mkdir -p $(XHOST_ROOT)/usr/lib/xorg $(XHOST_ROOT)/usr/share/X11
	cp /usr/lib/Xorg $(XHOST_ROOT)/usr/lib/Xorg
	cp /usr/lib/xorg/protocol.txt $(XHOST_ROOT)/usr/lib/xorg/protocol.txt
	cp -rL /usr/lib/xorg/modules $(XHOST_ROOT)/usr/lib/xorg/modules
	cp -rL /usr/share/X11/xkb $(XHOST_ROOT)/usr/share/X11/
	cp -rL /usr/share/X11/locale $(XHOST_ROOT)/usr/share/X11/
	cp /usr/share/X11/Xcms.txt /usr/share/X11/XErrorDB $(XHOST_ROOT)/usr/share/X11/
	ldd /usr/bin/udevadm "$(VM_SERVER)" build/xhost/init $(XHOST_XORG_LIBS) \
		| awk '$$2 == "=>" && $$3 ~ /^\// {print $$3}' | sort -u | xargs -r cp -L -t $(XHOST_ROOT)/usr/lib/
	zstd -dc $(VKMS_MODULES)/kernel/drivers/input/misc/uinput.ko.zst > $(XHOST_ROOT)/uinput.ko
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/vkms/vkms.ko.zst > $(XHOST_ROOT)/vkms.ko
	cd $(XHOST_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	$(VM_RUN) -- timeout -k 2 50 $(VM_QEMU) -m 640M -display none \
	  > build/xhost/console.log 2>&1 || { \
	    grep -E '^(Guest|Nested|Parent|raw h/v|LOPIX_XHOST)' build/xhost/console.log | tail -n 80; exit 1; }
	@grep -E '^(Guest|Nested|Parent|raw h/v|LOPIX_XHOST)' build/xhost/console.log | tail -n 40
	@grep -q '^LOPIX_XHOST_PASS' build/xhost/console.log
	@grep -q '^Guest stock Xorg modesetting software and libinput synthetic mouse ready' build/xhost/console.log
	@grep -q '^Nested vertical wheel fractional steps and reversal passed' build/xhost/console.log
	@grep -q '^Nested horizontal wheel quarter steps and reversal passed' build/xhost/console.log
	@grep -q '^Nested wheel outside the host viewport did not reach inner clients' build/xhost/console.log
	@grep -q '^Nested wheel re-entry did not replay outside scrolling' build/xhost/console.log
	@grep -q '^Nested quick re-entry preserved a single fractional wheel sample' build/xhost/console.log
	@grep -q '^Nested stationary wheel produced no synthetic pointer motion' build/xhost/console.log
