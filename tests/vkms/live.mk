# Opt-in diskless live display. The guest runs Lopix on virtio-gpu with its
# own seat, input devices, authority file and X11 socket. QEMU exposes only a
# VNC UNIX socket in a new private directory; no host TCP, display, device,
# credential, home, DBus or shared filesystem is visible to the sandbox.
LIVE_DIR ?= build/live
LIVE_ROOT = $(LIVE_DIR)/root
LIVE_INIT = $(LIVE_DIR)/init
LIVE_INITRAMFS = $(LIVE_DIR)/initramfs
LIVE_DESKTOP_SRC ?= tests/vkms/live_desktop.fsc
LIVE_DESKTOP = $(LIVE_DIR)/live-desktop
LIVE_VIEWER ?= build/test-live_viewer
LIVE_EXTRA_LIBS ?=
LIVE_SMP ?= 2
LIVE_RAM ?= 1024M
LIVE_BOOT_TIMEOUT ?= 60
LIVE_SESSION_VIEWER ?= 0
LIVE_FONTS = /usr/share/fonts/TTF/DejaVuSans.ttf /usr/share/fonts/TTF/DejaVuSans-Bold.ttf \
	/usr/share/fonts/TTF/DejaVuSansMono.ttf /usr/share/fonts/TTF/DejaVuSansMono-Bold.ttf

$(LIVE_INIT): tests/vkms/live.fsc tests/vkms/boot.fsc Makefile tests/vkms/live.mk | build
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors tests/vkms/live.fsc -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

$(LIVE_DESKTOP): $(LIVE_DESKTOP_SRC) Makefile tests/vkms/live.mk | build
	mkdir -p $(@D)
	$(COMPILE) --mem-warnings-as-errors $(LIVE_DESKTOP_SRC) -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

$(LIVE_INITRAMFS): $(LIVE_INIT) $(LIVE_DESKTOP) $(VM_SERVER) tests/vkms/live.mk Makefile | build
	@test -x "$(VKMS_QEMU)" || { echo "live: $(VKMS_QEMU) is missing"; exit 1; }
	@test -e "$(VKMS_MODULES)/vmlinuz" || { echo "live: $(VKMS_MODULES)/vmlinuz is missing"; exit 1; }
	@for f in $(LIVE_FONTS) /etc/fonts/fonts.conf /etc/fonts/conf.d /usr/share/libinput \
	    /usr/lib/udev/rules.d/60-input-id.rules \
	    $(VKMS_MODULES)/kernel/drivers/virtio/virtio_dma_buf.ko.zst \
	    $(VKMS_MODULES)/kernel/drivers/gpu/drm/virtio/virtio-gpu.ko.zst \
	    $(VKMS_MODULES)/kernel/drivers/virtio/virtio_input.ko.zst; do \
	  test -e "$$f" || { echo "live: missing $$f"; exit 1; }; \
	done
	rm -rf $(LIVE_ROOT)
	mkdir -p $(addprefix $(LIVE_ROOT)/,bin etc/fonts dev proc sys/kernel/debug run tmp usr/lib usr/share/fonts usr/lib/udev/rules.d var/cache/fontconfig)
	ln -s usr/lib $(LIVE_ROOT)/lib64
	ln -s usr/lib $(LIVE_ROOT)/lib
	chmod 1777 $(LIVE_ROOT)/tmp $(LIVE_ROOT)/var/cache/fontconfig
	cp $(LIVE_INIT) $(LIVE_ROOT)/init
	touch $(LIVE_ROOT)/lopix-vkms-initramfs
	cp "$(VM_SERVER)" $(LIVE_ROOT)/bin/lopix-server
	cp "$(LIVE_DESKTOP)" $(LIVE_ROOT)/bin/live-desktop
	cp $(VKMS_BIN)/busybox $(VKMS_BIN)/seatd $(LIVE_ROOT)/bin/
	cp /usr/bin/udevadm $(LIVE_ROOT)/bin/systemd-udevd
	cp /usr/bin/udevadm $(LIVE_ROOT)/bin/udevadm
	cp -rL /usr/share/libinput $(LIVE_ROOT)/usr/share/
	cp /usr/lib/udev/rules.d/60-input-id.rules $(LIVE_ROOT)/usr/lib/udev/rules.d/
	cp -rL /etc/fonts/fonts.conf /etc/fonts/conf.d $(LIVE_ROOT)/etc/fonts/
	cp -L $(LIVE_FONTS) $(LIVE_ROOT)/usr/share/fonts/
	cp -L $(VKMS_LIBS) $(LIVE_ROOT)/usr/lib/
	ldd /usr/bin/udevadm "$(VM_SERVER)" "$(LIVE_DESKTOP)" "$(LIVE_INIT)" $(VKMS_BIN)/seatd $(VKMS_LIBS) $(LIVE_EXTRA_LIBS) \
	  | awk '$$2 == "=>" && $$3 ~ /^\// {print $$3}' | sort -u | xargs -r cp -L -t $(LIVE_ROOT)/usr/lib/
	zstd -dc $(VKMS_MODULES)/kernel/drivers/virtio/virtio_dma_buf.ko.zst > $(LIVE_ROOT)/virtio_dma_buf.ko
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/virtio/virtio-gpu.ko.zst > $(LIVE_ROOT)/virtio-gpu.ko
	zstd -dc $(VKMS_MODULES)/kernel/drivers/virtio/virtio_input.ko.zst > $(LIVE_ROOT)/virtio_input.ko
	cd $(LIVE_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs

.PHONY: live-image live-display live-display-headless live-session
live-image: $(LIVE_INITRAMFS)
	@:

live-display: $(LIVE_INITRAMFS) $(LIVE_VIEWER)
	@$(MAKE) --no-print-directory live-session LIVE_SESSION_VIEWER=1

live-display-headless: $(LIVE_INITRAMFS)
	@$(MAKE) --no-print-directory live-session LIVE_SESSION_VIEWER=0

# Keep the UNIX socket path short (sun_path is 108 bytes), unique and 0700.
live-session:
	@set -eu; \
	private=$$(mktemp -d /tmp/lopix-live.XXXXXX); \
	log="$$private/console.log"; \
	sock="$$private/display.sock"; \
	qpid=""; \
	viewer_pid=""; \
	cleanup() { \
	  status=$$?; \
	  trap - EXIT INT TERM HUP; \
	  if [ -n "$$viewer_pid" ] && kill -0 "$$viewer_pid" 2>/dev/null; then \
	    kill -TERM "$$viewer_pid" 2>/dev/null || true; \
	    vn=0; \
	    while kill -0 "$$viewer_pid" 2>/dev/null && [ "$$vn" -lt 20 ]; do sleep 0.1; vn=$$((vn+1)); done; \
	    if kill -0 "$$viewer_pid" 2>/dev/null; then kill -KILL "$$viewer_pid" 2>/dev/null || true; fi; \
	  fi; \
	  if [ -n "$$viewer_pid" ]; then wait "$$viewer_pid" 2>/dev/null || true; fi; \
	  if [ -n "$$qpid" ] && kill -0 "$$qpid" 2>/dev/null; then \
	    kill -TERM "$$qpid" 2>/dev/null || true; \
	    qn=0; \
	    while kill -0 "$$qpid" 2>/dev/null && [ "$$qn" -lt 50 ]; do sleep 0.1; qn=$$((qn+1)); done; \
	    if kill -0 "$$qpid" 2>/dev/null; then kill -KILL "$$qpid" 2>/dev/null || true; fi; \
	  fi; \
	  if [ -n "$$qpid" ]; then wait "$$qpid" 2>/dev/null || true; fi; \
	  rm -rf -- "$$private"; \
	  exit "$$status"; \
	}; \
	trap cleanup EXIT; \
	trap 'exit 130' INT; \
	trap 'exit 143' TERM; \
	trap 'exit 129' HUP; \
	chmod 700 "$$private"; \
	tools="$(if $(strip $(VKMS_TOOLS)),$(abspath $(VKMS_TOOLS)),)"; \
	if [ -z "$$tools" ] || [ ! -x "$$tools/usr/bin/qemu-system-x86_64" ] || \
	   [ ! -f "$$tools/usr/lib/qemu/hw-display-virtio-gpu-pci.so" ] || \
	   [ ! -f "$$tools/usr/lib/qemu/hw-display-virtio-gpu.so" ]; then \
	  echo "live: set VKMS_TOOLS to a QEMU runtime tree" >&2; \
	  exit 1; \
	fi; \
	if [ ! -e "$(VKMS_MODULES)/vmlinuz" ]; then \
	  echo "live: $(VKMS_MODULES)/vmlinuz is missing" >&2; \
	  exit 1; \
	fi; \
	if [ ! -f "$(abspath $(LIVE_INITRAMFS))" ]; then \
	  echo "live: $(LIVE_INITRAMFS) is missing" >&2; \
	  exit 1; \
	fi; \
	lddout=$$(LD_LIBRARY_PATH="$$tools/usr/lib" ldd \
	  "$$tools/usr/bin/qemu-system-x86_64" \
	  "$$tools/usr/lib/qemu/hw-display-virtio-gpu-pci.so" \
	  "$$tools/usr/lib/qemu/hw-display-virtio-gpu.so" 2>&1 || true); \
	if printf '%s\n' "$$lddout" | grep -q 'not found'; then \
	  echo "live: QEMU runtime libraries are missing" >&2; \
	  printf '%s\n' "$$lddout" | grep 'not found' >&2; \
	  exit 1; \
	fi; \
	libs=$$(printf '%s\n' "$$lddout" | awk '$$2 == "=>" && $$3 ~ /^\// {print $$3}' | sort -u); \
	if [ -z "$$libs" ]; then \
	  echo "live: QEMU library inspection failed" >&2; \
	  exit 1; \
	fi; \
	set -- bwrap --unshare-all --die-with-parent --new-session --clearenv \
	  --ro-bind "$(VKMS_MODULES)/vmlinuz" /kernel \
	  --ro-bind "$(abspath $(LIVE_INITRAMFS))" /initramfs \
	  --ro-bind "$$tools/usr" /tools/usr \
	  --dir /usr/lib \
	  --symlink usr/lib /lib \
	  --symlink usr/lib /lib64 \
	  --symlink lib /usr/lib64 \
	  --dev /dev \
	  --dev-bind /dev/kvm /dev/kvm \
	  --proc /proc \
	  --tmpfs /tmp \
	  --tmpfs /run \
	  --dir /run/live \
	  --bind "$$private" /run/live \
	  --setenv PATH /tools/usr/bin \
	  --setenv HOME /tmp \
	  --setenv LANG C \
	  --setenv QEMU_MODULE_DIR /tools/usr/lib/qemu \
	  --setenv LD_LIBRARY_PATH /tools/usr/lib \
	  --chdir /tmp; \
	for lib in $$libs; do \
	  case "$$lib" in "$$tools"/*) continue ;; esac; \
	  set -- "$$@" --ro-bind "$$(readlink -f "$$lib")" "/usr/lib/$${lib##*/}"; \
	done; \
	set -- "$$@" -- /tools/usr/bin/qemu-system-x86_64 -L /tools/usr/share/qemu \
	  -no-user-config -nodefaults -cpu host -accel kvm -no-reboot \
	  -smp $(LIVE_SMP) -m $(LIVE_RAM) \
	  -display vnc=unix:/run/live/display.sock \
	  -device virtio-gpu-pci,xres=1024,yres=768 \
	  -device virtio-keyboard-pci -device virtio-tablet-pci \
	  -nic none -monitor none -serial stdio \
	  -kernel /kernel -initrd /initramfs \
	  -append "console=ttyS0 panic=-1 loglevel=4"; \
	nice -n 10 "$$@" < /dev/null > "$$log" 2>&1 & \
	qpid=$$!; \
	limit=$$(($(LIVE_BOOT_TIMEOUT) * 10)); \
	ready=0; \
	n=0; \
	while [ "$$n" -lt "$$limit" ]; do \
	  if grep -q '^LOPIX_LIVE_READY' "$$log" 2>/dev/null; then ready=1; break; fi; \
	  if ! kill -0 "$$qpid" 2>/dev/null; then break; fi; \
	  sleep 0.1; \
	  n=$$((n+1)); \
	done; \
	if [ "$$ready" -ne 1 ]; then \
	  echo "live: guest did not become ready" >&2; \
	  if [ -f "$$log" ]; then tail -n 60 "$$log" >&2 || true; fi; \
	  exit 1; \
	fi; \
	if [ ! -S "$$sock" ]; then \
	  echo "live: guest started without a VNC socket" >&2; \
	  if [ -f "$$log" ]; then tail -n 60 "$$log" >&2 || true; fi; \
	  exit 1; \
	fi; \
	if [ "$(LIVE_SESSION_VIEWER)" = "0" ]; then \
	  printf '%s\n' "$$sock"; \
	  while kill -0 "$$qpid" 2>/dev/null; do sleep 0.2; done; \
	  set +e; wait "$$qpid"; qstatus=$$?; set -e; \
	  qpid=""; \
	  if grep -q '^LOPIX_LIVE_FAIL' "$$log" 2>/dev/null; then \
	    echo "live: guest reported failure" >&2; \
	    tail -n 60 "$$log" >&2 || true; \
	    exit 1; \
	  fi; \
	  if [ "$$qstatus" -ne 0 ]; then \
	    echo "live: QEMU exited with status $$qstatus" >&2; \
	    tail -n 60 "$$log" >&2 || true; \
	    exit 1; \
	  fi; \
	  if ! grep -q '^LOPIX_LIVE_PASS' "$$log" 2>/dev/null; then \
	    echo "live: guest stopped without completing" >&2; \
	    tail -n 60 "$$log" >&2 || true; \
	    exit 1; \
	  fi; \
	  exit 0; \
	fi; \
	"$(LIVE_VIEWER)" "$$sock" & \
	viewer_pid=$$!; \
	set +e; wait "$$viewer_pid"; vstatus=$$?; set -e; \
	viewer_pid=""; \
	sleep 0.1; \
	if kill -0 "$$qpid" 2>/dev/null; then \
	  qalive=1; \
	  kill -TERM "$$qpid" 2>/dev/null || true; \
	else \
	  qalive=0; \
	fi; \
	set +e; wait "$$qpid"; qstatus=$$?; set -e; \
	qpid=""; \
	if [ "$$vstatus" -ne 0 ]; then \
	  echo "live: viewer exited with status $$vstatus" >&2; \
	  if [ -f "$$log" ]; then tail -n 40 "$$log" >&2 || true; fi; \
	  exit "$$vstatus"; \
	fi; \
	if grep -q '^LOPIX_LIVE_FAIL' "$$log" 2>/dev/null; then \
	  echo "live: guest reported failure" >&2; \
	  tail -n 60 "$$log" >&2 || true; \
	  exit 1; \
	fi; \
	if [ "$$qalive" -eq 0 ]; then \
	  if ! grep -q '^LOPIX_LIVE_PASS' "$$log" 2>/dev/null; then \
	    echo "live: guest stopped without completing" >&2; \
	    tail -n 60 "$$log" >&2 || true; \
	    exit 1; \
	  fi; \
	  if [ "$$qstatus" -ne 0 ]; then \
	    echo "live: QEMU exited with status $$qstatus" >&2; \
	    tail -n 60 "$$log" >&2 || true; \
	    exit 1; \
	  fi; \
	fi; \
	exit 0
