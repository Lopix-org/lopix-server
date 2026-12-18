# Override FICSHC and FICSH_ROOT for other installations.
FICSH_ROOT ?= $(HOME)/Desktop/FicshScript
FICSHC ?= $(if $(wildcard $(FICSH_ROOT)/build/ficshc),$(FICSH_ROOT)/build/ficshc,ficshc)
FLAGS ?= -O2 --memory=fast
COMPILE = $(FICSHC) -I src -I tests -I $(FICSH_ROOT) $(FLAGS)
SOURCES := $(wildcard src/*.fsc)
BINARY := build/lopix-server

.PHONY: all check clean
all: $(BINARY)

build:
	mkdir -p build

$(BINARY): $(SOURCES) Makefile | build
	$(COMPILE) src/main.fsc -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

check:
	$(COMPILE) --check --mem-warnings-as-errors src/main.fsc

clean:
	rm -rf build

UNIT_NAMES := draw prop_cases color_cases window_cases input_cases shm_cases render_cases xi_cases regions_cases monitor_cases composite_cases sync_cases present_cases dri3_cases glx_cases native_input_cases scanout_cases platform_cases xkb_cases transfer_cases vidmode_cases session_cases layout_cases
UNIT_BINS := $(addprefix build/test-,$(UNIT_NAMES))

build/test-live: tests/xi_live.fsc tests/render_live.fsc tests/nested_live.fsc tests/composite_live.fsc tests/sync_live.fsc tests/present_live.fsc tests/vulkan_live.fsc tests/glx_live.fsc tests/dri3_live.fsc tests/wm_live.fsc tests/sdl_live.fsc tests/clipboard_live.fsc tests/egl_live.fsc tests/xkb_live.fsc tests/vidmode_live.fsc tests/session_live.fsc

build/test-%: tests/%.fsc $(SOURCES) Makefile | build
	$(COMPILE) --mem-warnings-as-errors $< -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

.PHONY: test integration
test: check $(UNIT_BINS)
	@set -e; for binary in $(UNIT_BINS); do echo "$$binary"; "$$binary"; done

integration: $(BINARY) build/test-live build/test-wire_client build/test-layout_live
	timeout 30 build/test-live
	timeout 30 build/test-layout_live

.PHONY: gpu
gpu: $(BINARY) build/test-live
	timeout 40 build/test-live --vulkan

# Optional diskless KVM regression. VKMS_TOOLS may point at an extracted
# directory containing usr/bin, usr/lib and usr/share/qemu.
VKMS_TOOLS ?=
VKMS_KERNEL ?= $(shell uname -r)
VKMS_MODULES = /usr/lib/modules/$(VKMS_KERNEL)
VKMS_ROOT = build/vm/root
VKMS_BIN = $(VKMS_TOOLS)/usr/bin
VKMS_LIB = $(VKMS_TOOLS)/usr/lib
VKMS_QEMU = $(VKMS_BIN)/qemu-system-x86_64
VKMS_FIRMWARE = $(VKMS_TOOLS)/usr/share/qemu
VKMS_LIBS = /usr/lib/libkmod.so.2 /usr/lib/libinput.so.10 /usr/lib/libudev.so.1 $(VKMS_LIB)/libseat.so.1

build/vm/init: tests/vkms/init.fsc tests/vkms/devices.fsc tests/vkms/crc.fsc Makefile | build
	mkdir -p build/vm
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors $< -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

.PHONY: vkms
vkms: $(BINARY) build/vm/init
	@test -e $(VKMS_MODULES)/vmlinuz && test -x $(VKMS_QEMU)
	rm -rf build/vm/root
	mkdir -p $(addprefix $(VKMS_ROOT)/,bin dev proc sys run tmp usr/lib usr/share)
	ln -s usr/lib $(VKMS_ROOT)/lib64
	ln -s usr/lib $(VKMS_ROOT)/lib
	cp build/vm/init $(VKMS_ROOT)/init
	touch $(VKMS_ROOT)/lopix-vkms-initramfs
	cp $(BINARY) $(VKMS_BIN)/busybox $(VKMS_BIN)/seatd $(VKMS_ROOT)/bin/
	cp -r /usr/share/libinput $(VKMS_ROOT)/usr/share/
	mkdir -p $(VKMS_ROOT)/usr/lib/udev/rules.d
	cp /usr/lib/udev/rules.d/60-input-id.rules $(VKMS_ROOT)/usr/lib/udev/rules.d/
	cp /usr/bin/udevadm $(VKMS_ROOT)/bin/systemd-udevd
	zstd -dc $(VKMS_MODULES)/kernel/drivers/input/misc/uinput.ko.zst > $(VKMS_ROOT)/uinput.ko
	cp -L $(VKMS_LIBS) $(VKMS_ROOT)/usr/lib/
	ldd /usr/bin/udevadm $(BINARY) build/vm/init $(VKMS_BIN)/seatd $(VKMS_LIBS) | awk '$$2 == "=>" && $$3 ~ /^\// {print $$3}' | sort -u | xargs -r cp -L -t $(VKMS_ROOT)/usr/lib/
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/vkms/vkms.ko.zst > $(VKMS_ROOT)/vkms.ko
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	LD_LIBRARY_PATH=$(VKMS_LIB) timeout 35 $(VKMS_QEMU) -L $(VKMS_FIRMWARE) -no-user-config -nodefaults -cpu host -accel kvm -m 640M -no-reboot -display none -serial stdio -nic none -monitor none -kernel $(VKMS_MODULES)/vmlinuz -initrd build/vm/initramfs -append "console=ttyS0 panic=-1 loglevel=4" > build/vm/console.log 2>&1 || { tail -n 40 build/vm/console.log; exit 1; }
	tail -n 20 build/vm/console.log
	grep -q '^LOPIX_VKMS_PASS' build/vm/console.log

build/test-toolkit_live build/test-browser_live: tests/clipboard_live.fsc tests/app_display.fsc

.PHONY: toolkits
toolkits: $(BINARY) build/test-toolkit_live
	timeout 40 build/test-toolkit_live

.PHONY: soak
soak: $(BINARY) build/test-soak
	timeout 30 build/test-soak

.PHONY: browsers
browsers: $(BINARY) build/test-browser_live
	timeout 40 build/test-browser_live firefox
	timeout 40 build/test-browser_live chromium

.PHONY: wine
wine: $(BINARY) build/test-wine_live
	timeout 75 build/test-wine_live

build/test-electron_live: tests/clipboard_live.fsc tests/app_display.fsc

.PHONY: electron
electron: $(BINARY) build/test-electron_live
	timeout 65 build/test-electron_live

build/test-layout_live: tests/xkb_live.fsc

.PHONY: applications
applications: toolkits browsers electron wine
