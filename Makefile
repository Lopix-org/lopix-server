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

$(BINARY): $(SOURCES) VERSION Makefile | build
	$(COMPILE) src/main.fsc -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

check:
	$(COMPILE) --check --mem-warnings-as-errors src/main.fsc

clean:
	rm -rf build

UNIT_NAMES := draw arc_cases prop_cases color_cases window_cases input_cases shm_cases render_cases xi_cases regions_cases fixes_cases cursor_cases monitor_cases composite_cases sync_cases present_cases frameclock_cases timeline_cases dri3_cases glx_cases native_input_cases scanout_cases saver_cases platform_cases xkb_cases transfer_cases vidmode_cases session_cases layout_cases xres_cases
UNIT_BINS := $(addprefix build/test-,$(UNIT_NAMES))

build/test-live: tests/xi_live.fsc tests/render_live.fsc tests/nested_live.fsc tests/composite_live.fsc tests/sync_live.fsc tests/present_live.fsc tests/vulkan_live.fsc tests/glx_live.fsc tests/dri3_live.fsc tests/wm_live.fsc tests/sdl_live.fsc tests/clipboard_live.fsc tests/egl_live.fsc tests/xkb_live.fsc tests/vidmode_live.fsc tests/session_live.fsc tests/fixes_live.fsc tests/saver_live.fsc tests/xres_live.fsc

build/test-%: tests/%.fsc $(SOURCES) Makefile | build
	$(COMPILE) --mem-warnings-as-errors $< -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

RENDER_NODE ?=
RENDER_ARG = $(if $(RENDER_NODE),--render-node "$(RENDER_NODE)")
.PHONY: test integration
test: check $(UNIT_BINS)
	@set -e; for binary in $(UNIT_BINS); do echo "$$binary"; "$$binary"; done

integration: $(BINARY) build/test-live build/test-wire_client build/test-layout_live
	timeout 30 build/test-live $(RENDER_ARG)
	timeout 30 build/test-layout_live

# A private /dev keeps automatic render-node discovery out of software CI.
# Export just the test executables into a writable, disposable build directory.
SOFTWARE_SESSION = bwrap --unshare-all --die-with-parent --new-session --clearenv \
	--ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/bin /bin \
	--symlink usr/lib /lib --symlink usr/lib64 /lib64 --dev /dev --proc /proc \
	--tmpfs /tmp --perms 1777 --dir /tmp/.X11-unix --setenv PATH /usr/bin:/bin --setenv HOME /tmp --setenv LANG C.UTF-8 \
	--setenv LIBGL_ALWAYS_SOFTWARE 1 --tmpfs /work --dir /work/build \
	$(foreach bin,$(filter build/%,$^),--ro-bind "$(CURDIR)/$(bin)" /work/$(bin)) \
	$(SOFTWARE_FIXTURES) --chdir /work --

.PHONY: test-software applications-software
test-software: check $(UNIT_BINS) $(BINARY) build/test-live build/test-wire_client build/test-layout_live build/test-refresh_live
	@$(SOFTWARE_SESSION) timeout 10 build/test-refresh_live 59.94
	@$(SOFTWARE_SESSION) timeout 10 build/test-refresh_live 144
	@set -e; for binary in $(UNIT_BINS) build/test-live build/test-layout_live; do \
	    echo "$$binary"; $(SOFTWARE_SESSION) timeout 45 "$$binary"; done

applications-software: $(BINARY) build/test-toolkit_live build/test-xdnd_live build/test-browser_live build/test-electron_live build/test-wine_live
	@set -e; for client in toolkit_live xdnd_live 'browser_live firefox' 'browser_live chromium' electron_live wine_live; do \
	    echo "$$client"; $(SOFTWARE_SESSION) timeout 75 build/test-$$client; done

.PHONY: raster raster-arcs perf editors gtk-editor qt-editor
build/test-raster_live: tests/arc_compare.fsc
build/test-raster_live build/test-gtk_workflow_live build/test-qt_workflow_live: tests/app_display.fsc tests/clipboard_live.fsc
raster: $(BINARY) build/test-raster_live
	$(SOFTWARE_SESSION) timeout 45 build/test-raster_live

raster-arcs: $(BINARY) build/test-raster_live
	$(SOFTWARE_SESSION) timeout 90 build/test-raster_live --arcs

perf: $(BINARY) build/test-perf_live
	$(SOFTWARE_SESSION) timeout 75 build/test-perf_live

editors: gtk-editor qt-editor
gtk-editor: $(BINARY) build/test-gtk_workflow_live
	$(SOFTWARE_SESSION) timeout 45 build/test-gtk_workflow_live

FEATHERPAD_ROOT ?=
qt-editor: private SOFTWARE_FIXTURES = $(if $(FEATHERPAD_ROOT),--ro-bind "$(FEATHERPAD_ROOT)" /featherpad)
qt-editor: $(BINARY) build/test-qt_workflow_live
	$(SOFTWARE_SESSION) timeout 45 build/test-qt_workflow_live $(if $(FEATHERPAD_ROOT),/featherpad)

.PHONY: gpu
gpu: $(BINARY) build/test-live
	timeout 40 build/test-live --vulkan $(RENDER_ARG)

# Optional diskless KVM regression. VKMS_TOOLS may point at an extracted
# directory containing usr/bin, usr/lib and usr/share/qemu.
VKMS_TOOLS ?=
VKMS_KERNEL ?= $(shell uname -r)
VKMS_MODULES = /usr/lib/modules/$(VKMS_KERNEL)
VKMS_VGEM ?= 0
VKMS_ROOT = build/vm/root
VKMS_BIN = $(VKMS_TOOLS)/usr/bin
VKMS_LIB = $(VKMS_TOOLS)/usr/lib
VKMS_QEMU = $(VKMS_BIN)/qemu-system-x86_64
VKMS_FIRMWARE = $(VKMS_TOOLS)/usr/share/qemu
VKMS_LIBS = /usr/lib/libkmod.so.2 /usr/lib/libinput.so.10 /usr/lib/libudev.so.1 $(VKMS_LIB)/libseat.so.1

build/vm/init: tests/vkms/init.fsc tests/vkms/devices.fsc tests/vkms/crc.fsc tests/vkms/scroll.fsc tests/vkms/timing.fsc tests/present_live.fsc Makefile | build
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
ifeq ($(VKMS_VGEM),1)
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/vgem/vgem.ko.zst > $(VKMS_ROOT)/vgem.ko
endif
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	LD_LIBRARY_PATH=$(VKMS_LIB) timeout 35 $(VKMS_QEMU) -L $(VKMS_FIRMWARE) -no-user-config -nodefaults -cpu host -accel kvm -m 640M -no-reboot -display none -serial stdio -nic none -monitor none -kernel $(VKMS_MODULES)/vmlinuz -initrd build/vm/initramfs -append "console=ttyS0 panic=-1 loglevel=4" > build/vm/console.log 2>&1 || { tail -n 40 build/vm/console.log; exit 1; }
	tail -n 20 build/vm/console.log
	grep -q '^LOPIX_VKMS_PASS' build/vm/console.log

build/test-toolkit_live build/test-browser_live: tests/clipboard_live.fsc tests/app_display.fsc

build/test-xdnd_live: tests/app_display.fsc tests/clipboard_live.fsc
.PHONY: toolkits
toolkits: $(BINARY) build/test-toolkit_live build/test-xdnd_live
	timeout 40 build/test-toolkit_live
	timeout 40 build/test-xdnd_live

SOAK_SECONDS ?= 8
SOAK_CLIENTS ?= 4
.PHONY: soak qualify-software
soak: $(BINARY) build/test-soak
	$(SOFTWARE_SESSION) timeout $$(( $(SOAK_SECONDS) + 30 )) build/test-soak --seconds "$(SOAK_SECONDS)" --clients "$(SOAK_CLIENTS)"

# Run timing-sensitive probes separately from the application launches.
qualify-software: test-software applications-software editors native-game raster-arcs
	$(MAKE) perf
	$(MAKE) soak

.PHONY: browsers
browsers: $(BINARY) build/test-browser_live
	timeout 40 build/test-browser_live firefox
	timeout 40 build/test-browser_live chromium

.PHONY: wine
wine: $(BINARY) build/test-wine_live
	timeout 75 build/test-wine_live

PROTON_ROOT ?=
.PHONY: proton
proton: $(BINARY) build/test-wine_live
	timeout 75 build/test-wine_live --proton $(if $(PROTON_ROOT),"$(PROTON_ROOT)")

BROGUE_ZIP ?=
BLOBBY_ROOT ?=
.PHONY: native-game proton-game proton-game-radv
build/test-native_game_live: tests/app_display.fsc tests/clipboard_live.fsc
native-game: $(BINARY) build/test-native_game_live
	timeout 45 build/test-native_game_live $(if $(BLOBBY_ROOT),"$(BLOBBY_ROOT)")

build/test-proton_game_live: tests/app_display.fsc tests/clipboard_live.fsc
proton-game: $(BINARY) build/test-proton_game_live
	timeout 75 build/test-proton_game_live "$(BROGUE_ZIP)" $(if $(PROTON_ROOT),"$(PROTON_ROOT)")
proton-game-radv: $(BINARY) build/test-proton_game_live
	timeout 75 build/test-proton_game_live --radv "$(BROGUE_ZIP)" $(if $(PROTON_ROOT),"$(PROTON_ROOT)")

STEAM_LIB32 ?= /usr/lib32
.PHONY: steam-bootstrap
build/test-steam_bootstrap: tests/app_display.fsc tests/clipboard_live.fsc
steam-bootstrap: $(BINARY) build/test-steam_bootstrap
	timeout 30 build/test-steam_bootstrap "$(STEAM_LIB32)"

build/test-electron_live: tests/clipboard_live.fsc tests/app_display.fsc

.PHONY: electron
electron: $(BINARY) build/test-electron_live
	timeout 65 build/test-electron_live

build/test-layout_live: tests/xkb_live.fsc
build/test-refresh_live: tests/vkms/timing.fsc tests/present_live.fsc tests/app_display.fsc tests/clipboard_live.fsc

.PHONY: applications
applications: toolkits browsers electron wine

XCOMPMGR ?= /usr/bin/xcompmgr
OFFICE_ROOT ?=
.PHONY: compositor office
compositor: $(BINARY) build/test-compositor_live
	timeout 40 build/test-compositor_live "$(XCOMPMGR)"

build/test-office_live: tests/app_display.fsc tests/clipboard_live.fsc
office: $(BINARY) build/test-office_live
	timeout 75 build/test-office_live $(if $(OFFICE_ROOT),"$(OFFICE_ROOT)")

PREFIX ?= /usr/local
BINDIR ?= $(PREFIX)/bin
MANDIR ?= $(PREFIX)/share/man
DOCDIR ?= $(PREFIX)/share/doc/lopix-server

.PHONY: install
install: $(BINARY)
	install -Dm755 $(BINARY) "$(DESTDIR)$(BINDIR)/lopix-server"
	install -Dm644 docs/lopix-server.1 "$(DESTDIR)$(MANDIR)/man1/lopix-server.1"
	install -dm755 "$(DESTDIR)$(DOCDIR)"
	install -m644 README.md docs/*.md "$(DESTDIR)$(DOCDIR)/"

# Build both archives from one local commit, even with a dirty working tree.
ifneq ($(filter dist package verify-package,$(MAKECMDGOALS)),)
REVISION := $(shell git rev-parse --verify HEAD)
SNAPSHOT := lopix-server-$(shell git show $(REVISION):VERSION)-$(shell git rev-parse --short=12 $(REVISION))
SOURCE_DATE_EPOCH ?= $(shell git show -s --format=%ct $(REVISION))
endif
.PHONY: dist package
dist: | build
	@set -eu; name="$(SNAPSHOT)"; test -n "$(REVISION)"; \
	 stage=$$(mktemp -d "$$PWD/build/dist.XXXXXXXX"); trap 'rm -rf "$$stage"' EXIT; \
	 git archive --format=tar --prefix="$$name/" "$(REVISION)" > "$$stage/source.tar"; \
	 gzip -n -9 < "$$stage/source.tar" > "$$stage/source.tar.gz"; \
	 mv "$$stage/source.tar.gz" "build/$$name.tar.gz"; \
	 sha256sum "build/$$name.tar.gz"

package: dist
	@set -eu; name="$(SNAPSHOT)"; platform="linux-$$(uname -m)"; \
	 stage=$$(mktemp -d "$$PWD/build/package.XXXXXXXX"); trap 'rm -rf "$$stage"' EXIT; \
	 export SOURCE_DATE_EPOCH="$(SOURCE_DATE_EPOCH)" LC_ALL=C TZ=UTC; umask 022; \
	 tar -xzf "build/$$name.tar.gz" -C "$$stage"; \
	 $(MAKE) -C "$$stage/$$name" install DESTDIR="$$stage/image" PREFIX=/usr; \
	 test "$$("$$stage/image/usr/bin/lopix-server" --version)" = "lopix-server $$(cat "$$stage/$$name/VERSION")"; \
	 tar --sort=name --owner=0 --group=0 --numeric-owner --mtime="@$$SOURCE_DATE_EPOCH" \
	     -cf "$$stage/image.tar" -C "$$stage/image" usr; \
	 gzip -n -9 < "$$stage/image.tar" > "$$stage/image.tar.gz"; \
	 mv "$$stage/image.tar.gz" "build/$$name-$$platform.tar.gz"; \
	 sha256sum "build/$$name-$$platform.tar.gz"

# Compare two fresh builds of the same revision. Test clients come from the
# source archive, the server exclusively from the unpacked binary archive.
.PHONY: verify-package check-installed
verify-package: package
	@set -eu; name="$(SNAPSHOT)"; platform="linux-$$(uname -m)"; \
	 stage=$$(mktemp -d "$$PWD/build/verify.XXXXXXXX"); trap 'rm -rf "$$stage"' EXIT; \
	 sha256sum "build/$$name.tar.gz" "build/$$name-$$platform.tar.gz" > "$$stage/sums"; \
	 $(MAKE) -s package REVISION="$(REVISION)" SOURCE_DATE_EPOCH="$(SOURCE_DATE_EPOCH)"; \
	 sha256sum -c "$$stage/sums"; \
	 tar -xzf "build/$$name.tar.gz" -C "$$stage"; \
	 tar -xzf "build/$$name-$$platform.tar.gz" -C "$$stage"; \
	 test -s "$$stage/usr/share/man/man1/lopix-server.1"; \
	 test -s "$$stage/usr/share/doc/lopix-server/status.md"; \
	 $(MAKE) -C "$$stage/$$name" check-installed INSTALLED_SERVER="$$stage/usr/bin/lopix-server"

check-installed: private SOFTWARE_FIXTURES = --ro-bind "$(INSTALLED_SERVER)" /work/$(BINARY)
check-installed: build/test-live build/test-wire_client build/test-layout_live build/test-refresh_live
	@test -x "$(INSTALLED_SERVER)"
	$(SOFTWARE_SESSION) timeout 45 build/test-live
	$(SOFTWARE_SESSION) timeout 45 build/test-layout_live
	$(SOFTWARE_SESSION) timeout 10 build/test-refresh_live 59.94
	$(SOFTWARE_SESSION) timeout 10 build/test-refresh_live 144
