XHOST_DIR ?= build/xhost
XHOST_ROOT = $(XHOST_DIR)/root
XHOST_TRACE ?= 0
XHOST_PRIME ?= 0
XHOST_XORG_MODULES ?= /usr/lib/xorg/modules
XHOST_XORG_MODULES_DIR := $(patsubst %/,%,$(strip $(XHOST_XORG_MODULES)))
XHOST_XORG_MODULE_DIRS := $(if $(XHOST_XORG_MODULES_DIR),$(XHOST_XORG_MODULES_DIR) $(patsubst %/,%,$(sort $(wildcard $(XHOST_XORG_MODULES_DIR)/*/))))
XHOST_XORG_DETECTED_DIR := $(firstword $(foreach d,$(XHOST_XORG_MODULE_DIRS),$(if $(wildcard $(d)/drivers/modesetting_drv.so),$(if $(wildcard $(d)/input/libinput_drv.so),$(d)))))
XHOST_XORG_MODULE_DIR ?= $(if $(XHOST_XORG_DETECTED_DIR),$(XHOST_XORG_DETECTED_DIR),$(XHOST_XORG_MODULES_DIR))
XHOST_XORG_MODULE_FILES = \
	$(XHOST_XORG_MODULE_DIR)/drivers/modesetting_drv.so \
	$(XHOST_XORG_MODULE_DIR)/input/libinput_drv.so \
	$(XHOST_XORG_MODULE_DIR)/libexa.so \
	$(XHOST_XORG_MODULE_DIR)/libshadow.so \
	$(XHOST_XORG_MODULE_DIR)/libshadowfb.so \
	$(XHOST_XORG_MODULE_DIR)/libwfb.so
XHOST_XORG_LIBS = /usr/lib/Xorg /usr/bin/xkbcomp $(XHOST_XORG_MODULE_FILES)
XHOST_FIXTURES = /usr/bin/udevadm /usr/share/libinput \
	/usr/lib/udev/rules.d/60-input-id.rules /usr/lib/xorg/protocol.txt \
	/usr/share/X11/xkb /usr/share/X11/locale /usr/share/X11/Xcms.txt \
	/usr/share/X11/XErrorDB $(XHOST_XORG_MODULES)

build/xhost/init: tests/vkms/xhost.fsc tests/vkms/boot.fsc tests/vkms/scroll.fsc tests/vkms/wheel_order.fsc tests/vkms/devices.fsc tests/guest_devices.fsc Makefile tests/vkms/xhost.mk | build
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors tests/vkms/xhost.fsc -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

.PHONY: xhost-preflight preflight
xhost-preflight:
	@case '$(XHOST_TRACE)' in 0|1) ;; *) echo "xhost: XHOST_TRACE must be exactly 0 or 1"; exit 1;; esac
	@case '$(XHOST_PRIME)' in 0|1) ;; *) echo "xhost: XHOST_PRIME must be exactly 0 or 1"; exit 1;; esac
	@test -n "$(XHOST_XORG_MODULE_DIR)" || { echo "xhost: XHOST_XORG_MODULE_DIR is empty"; exit 1; }
	@test -e "$(XHOST_XORG_MODULE_DIR)/drivers/modesetting_drv.so" && \
	  test -e "$(XHOST_XORG_MODULE_DIR)/input/libinput_drv.so" || \
	  { echo "xhost: $(XHOST_XORG_MODULE_DIR) lacks both modesetting and libinput drivers"; exit 1; }
	@for f in $(XHOST_XORG_LIBS) $(XHOST_FIXTURES); do \
	  test -e "$$f" || { echo "xhost: missing $$f (check XHOST_XORG_MODULES or XHOST_XORG_MODULE_DIR)"; exit 1; }; \
	done
	@echo "xhost: using stock Xorg modules from $(XHOST_XORG_MODULE_DIR)"

preflight: xhost-preflight

# Opt-in diskless guest. The stock Xorg binary, modules and data are copied
# into its private initramfs and invoked only inside QEMU. The host keeps its
# own /dev, input devices, display sockets and desktop.
.PHONY: xhost
xhost: private VM_DIR = build/xhost
xhost: xhost-preflight $(VM_SERVER) build/xhost/init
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
ifeq ($(XHOST_PRIME),1)
	touch $(XHOST_ROOT)/check-xhost-prime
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
	cp -rL "$(XHOST_XORG_MODULES)" $(XHOST_ROOT)/usr/lib/xorg/modules
	cp -rL /usr/share/X11/xkb $(XHOST_ROOT)/usr/share/X11/
	cp -rL /usr/share/X11/locale $(XHOST_ROOT)/usr/share/X11/
	cp /usr/share/X11/Xcms.txt /usr/share/X11/XErrorDB $(XHOST_ROOT)/usr/share/X11/
	ldd /usr/bin/udevadm "$(VM_SERVER)" build/xhost/init $(XHOST_XORG_LIBS) \
		| awk '$$2 == "=>" && $$3 ~ /^\// {print $$3}' | sort -u | xargs -r cp -L -t $(XHOST_ROOT)/usr/lib/
	zstd -dc $(VKMS_MODULES)/kernel/drivers/input/misc/uinput.ko.zst > $(XHOST_ROOT)/uinput.ko
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/vkms/vkms.ko.zst > $(XHOST_ROOT)/vkms.ko
	cd $(XHOST_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	@echo "xhost: run $(if $(filter 1,$(XHOST_PRIME)),primed path (XHOST_PRIME=1),cold path (XHOST_PRIME=0)) with $(if $(filter 1,$(XHOST_TRACE)),passive XI2 trace (XHOST_TRACE=1),trace off (XHOST_TRACE=0))"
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
	@grep -q '^Wheel order probe passed source ' build/xhost/console.log
	@! grep -q '^Wheel order probe failed:' build/xhost/console.log
ifeq ($(XHOST_TRACE),1)
	@grep -q '^Parent passive XI2 trace active (XHOST_TRACE=1)' build/xhost/console.log
	@grep -Eq '^Parent passive XI2 trace summary events [1-9][0-9]* device_changed [1-9][0-9]* motion [1-9][0-9]* .* bad 0' build/xhost/console.log
	@! grep -q '^Parent passive XI2 trace truncated' build/xhost/console.log
	@! grep -q '^Parent passive XI2 trace watcher reached its bounded limit' build/xhost/console.log
	@grep -Eq '^Parent passive XI2 trace evidence source [1-9][0-9]* axes [1-9][0-9]*/[1-9][0-9]* matching_motion [1-9][0-9]* horizontal [1-9][0-9]* vertical [1-9][0-9]*' build/xhost/console.log
	@grep -Eq '^Parent passive XI2 trace transition switch 1 before_vertical 1 first_vertical_value -[0-9]+\.[0-9][0-9][0-9] expected_vertical_value -[0-9]+\.[0-9][0-9][0-9]' build/xhost/console.log
	@grep -q '^Parent passive XI2 trace X errors unexpected 0' build/xhost/console.log
	@grep -q '^Parent passive XI2 trace evidence valid' build/xhost/console.log
endif
