# Opt-in diskless live display. The guest runs Lopix on virtio-gpu with its
# own seat, input devices, authority file and X11 socket. QEMU exposes only a
# VNC UNIX socket in a new private directory; no host TCP, display, device,
# credential, home, DBus or shared filesystem is visible to the sandbox.
LIVE_DIR ?= build/live
LIVE_INITRAMFS = $(LIVE_DIR)/initramfs
LIVE_DESKTOP_SRC ?= tests/vkms/live_desktop.fsc
LIVE_VIEWER ?= build/test-live_viewer
LIVE_EXTRA_LIBS ?=
LIVE_SMP ?= 2
LIVE_RAM ?= 1024M
LIVE_BOOT_TIMEOUT ?= 60
LIVE_SESSION_VIEWER ?= 0
LIVE_FONTS = /usr/share/fonts/TTF/DejaVuSans.ttf /usr/share/fonts/TTF/DejaVuSans-Bold.ttf \
	/usr/share/fonts/TTF/DejaVuSansMono.ttf /usr/share/fonts/TTF/DejaVuSansMono-Bold.ttf

.PHONY: live-preflight live-package live-image live-display live-display-headless live-session

# Build the default server only when VM_SERVER is implicit. An explicit
# VM_SERVER is copied as given, even when it is older than this checkout.
ifeq ($(origin VM_SERVER),file)
LIVE_SERVER_DEP = $(BINARY)
else
LIVE_SERVER_DEP =
endif

live-preflight:
	@set -eu; \
	smp="$(LIVE_SMP)"; \
	ram="$(LIVE_RAM)"; \
	boot_timeout="$(LIVE_BOOT_TIMEOUT)"; \
	viewer="$(LIVE_SESSION_VIEWER)"; \
	live_dir="$(LIVE_DIR)"; \
	case "$$smp" in ''|*[!0-9]*) echo "live: LIVE_SMP must be a positive integer" >&2; exit 1;; esac; \
	while :; do case "$$smp" in 0?*) smp=$${smp#0};; *) break;; esac; done; \
	[ "$${#smp}" -le 2 ] && [ "$$smp" -ge 1 ] && [ "$$smp" -le 16 ] || \
	  { echo "live: LIVE_SMP must be between 1 and 16" >&2; exit 1; }; \
	case "$$boot_timeout" in ''|*[!0-9]*) \
	  echo "live: LIVE_BOOT_TIMEOUT must be an integer" >&2; exit 1;; esac; \
	while :; do case "$$boot_timeout" in 0?*) boot_timeout=$${boot_timeout#0};; *) break;; esac; done; \
	[ "$${#boot_timeout}" -le 3 ] && [ "$$boot_timeout" -ge 1 ] && [ "$$boot_timeout" -le 600 ] || \
	  { echo "live: LIVE_BOOT_TIMEOUT must be between 1 and 600" >&2; exit 1; }; \
	case "$$ram" in \
	  [0-9]*[Kk]) ram_num=$${ram%?}; ram_unit=K;; \
	  [0-9]*[Mm]) ram_num=$${ram%?}; ram_unit=M;; \
	  [0-9]*[Gg]) ram_num=$${ram%?}; ram_unit=G;; \
	  [0-9]*) ram_num="$$ram"; ram_unit=M;; \
	  *) echo "live: LIVE_RAM must be a bounded size such as 1024M" >&2; exit 1;; \
	esac; \
	case "$$ram_num" in ''|*[!0-9]*) \
	  echo "live: LIVE_RAM must be a bounded size such as 1024M" >&2; exit 1;; esac; \
	while :; do case "$$ram_num" in 0?*) ram_num=$${ram_num#0};; *) break;; esac; done; \
	ram="$$ram_num$$ram_unit"; \
	[ "$${#ram}" -le 7 ] && [ "$${#ram_num}" -le 5 ] && \
	  [ "$$ram_num" -ge 1 ] && [ "$$ram_num" -le 65536 ] || \
	  { echo "live: LIVE_RAM is out of range" >&2; exit 1; }; \
	[ "$$ram_unit" != G ] || [ "$$ram_num" -le 64 ] || \
	  { echo "live: LIVE_RAM is out of range" >&2; exit 1; }; \
	case "$$viewer" in 0|1) ;; *) echo "live: LIVE_SESSION_VIEWER must be 0 or 1" >&2; exit 1;; esac; \
	case "$$live_dir" in ''|/) echo "live: LIVE_DIR must be a build directory" >&2; exit 1;; esac; \
	[ "$${#live_dir}" -le 240 ] || { echo "live: LIVE_DIR is too long" >&2; exit 1; }; \
	case "$(VKMS_KERNEL)" in ''|*[!A-Za-z0-9._+-]*) \
	  echo "live: VKMS_KERNEL is not a kernel release name" >&2; exit 1;; esac; \
	test -e "$(VKMS_MODULES)/vmlinuz" || \
	  { echo "live: $(VKMS_MODULES)/vmlinuz is missing" >&2; exit 1; }

# Always package the requested kernel modules and binaries into a fresh
# private staging directory. Callers choose the staging directory and either
# rename its initramfs atomically or keep it private to one session. The
# libinput tablet quirk is guest-only and never changes host configuration.
live-package: live-preflight $(LIVE_SERVER_DEP)
	@set -eu; \
	stage="$(LIVE_PACKAGE_DIR)"; \
	test -n "$$stage" && test -d "$$stage" || \
	  { echo "live: internal staging directory is missing" >&2; exit 1; }; \
	test -f tests/vkms/live.fsc; \
	test -f tests/vkms/live-tablet.quirks; \
	test -f "$(LIVE_DESKTOP_SRC)" || { echo "live: $(LIVE_DESKTOP_SRC) is missing" >&2; exit 1; }; \
	test -x "$(VKMS_QEMU)" || { echo "live: $(VKMS_QEMU) is missing" >&2; exit 1; }; \
	test -f "$(VM_SERVER)" && test -x "$(VM_SERVER)" || \
	  { echo "live: $(VM_SERVER) is not executable" >&2; exit 1; }; \
	modules="$(VKMS_MODULES)"; \
	for f in $(LIVE_FONTS) /etc/fonts/fonts.conf /etc/fonts/conf.d /usr/share/libinput \
	    /usr/lib/udev/rules.d/60-input-id.rules \
	    "$$modules/kernel/drivers/virtio/virtio_dma_buf.ko.zst" \
	    "$$modules/kernel/drivers/gpu/drm/virtio/virtio-gpu.ko.zst" \
	    "$$modules/kernel/drivers/virtio/virtio_input.ko.zst" \
	    "$(VKMS_BIN)/busybox" "$(VKMS_BIN)/seatd"; do \
	  test -e "$$f" || { echo "live: missing $$f" >&2; exit 1; }; \
	done; \
	root="$$stage/root"; \
	mkdir -p "$$root"; \
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors tests/vkms/live.fsc -o "$$stage/init"; \
	$(COMPILE) --mem-warnings-as-errors "$(LIVE_DESKTOP_SRC)" -o "$$stage/live-desktop"; \
	mkdir -p "$$root/bin" "$$root/etc/fonts" "$$root/dev" "$$root/proc" \
	  "$$root/sys/kernel/debug" "$$root/run" "$$root/tmp" "$$root/usr/lib" \
	  "$$root/usr/share/fonts" "$$root/usr/lib/udev/rules.d" "$$root/var/cache/fontconfig"; \
	ln -s usr/lib "$$root/lib64"; \
	ln -s usr/lib "$$root/lib"; \
	chmod 1777 "$$root/tmp" "$$root/var/cache/fontconfig"; \
	cp "$$stage/init" "$$root/init"; \
	touch "$$root/lopix-vkms-initramfs"; \
	cp "$(VM_SERVER)" "$$root/bin/lopix-server"; \
	cp "$$stage/live-desktop" "$$root/bin/live-desktop"; \
	cp "$(VKMS_BIN)/busybox" "$(VKMS_BIN)/seatd" "$$root/bin/"; \
	cp /usr/bin/udevadm "$$root/bin/systemd-udevd"; \
	cp /usr/bin/udevadm "$$root/bin/udevadm"; \
	cp -rL /usr/share/libinput "$$root/usr/share/"; \
	cp tests/vkms/live-tablet.quirks "$$root/usr/share/libinput/"; \
	cp /usr/lib/udev/rules.d/60-input-id.rules "$$root/usr/lib/udev/rules.d/"; \
	cp -rL /etc/fonts/fonts.conf /etc/fonts/conf.d "$$root/etc/fonts/"; \
	cp -L $(LIVE_FONTS) "$$root/usr/share/fonts/"; \
	cp -L $(VKMS_LIBS) "$$root/usr/lib/"; \
	ldd /usr/bin/udevadm "$(VM_SERVER)" "$$stage/init" "$$stage/live-desktop" \
	  "$(VKMS_BIN)/seatd" $(VKMS_LIBS) $(LIVE_EXTRA_LIBS) \
	  | awk '$$2 == "=>" && $$3 ~ /^\// {print $$3}' | sort -u \
	  | xargs -r cp -L -t "$$root/usr/lib/"; \
	zstd -dc "$$modules/kernel/drivers/virtio/virtio_dma_buf.ko.zst" > "$$root/virtio_dma_buf.ko"; \
	zstd -dc "$$modules/kernel/drivers/gpu/drm/virtio/virtio-gpu.ko.zst" > "$$root/virtio-gpu.ko"; \
	zstd -dc "$$modules/kernel/drivers/virtio/virtio_input.ko.zst" > "$$root/virtio_input.ko"; \
	(cd "$$root" && find . -print0 | cpio --quiet -0oH newc --owner=0:0) > "$$stage/initramfs"

live-image: live-preflight $(LIVE_SERVER_DEP)
	@set -eu; \
	image="$(abspath $(LIVE_INITRAMFS))"; \
	out="$(abspath $(LIVE_DIR))"; \
	mkdir -p -- "$$out"; \
	stage=""; \
	cleanup() { \
	  _status=$$?; \
	  trap - EXIT INT TERM HUP; \
	  [ -z "$$stage" ] || rm -rf -- "$$stage"; \
	  exit "$$_status"; \
	}; \
	trap cleanup EXIT; \
	trap 'exit 130' INT; \
	trap 'exit 143' TERM; \
	trap 'exit 129' HUP; \
	stage=$$(mktemp -d "$$out/.image.XXXXXXXX"); \
	chmod 700 "$$stage"; \
	$(MAKE) --no-print-directory live-package LIVE_PACKAGE_DIR="$$stage"; \
	test -f "$$stage/initramfs" || \
	  { echo "live: packaged initramfs is missing" >&2; exit 1; }; \
	mv -f "$$stage/initramfs" "$$image"

live-display: live-preflight $(LIVE_VIEWER) $(LIVE_SERVER_DEP)
	@$(MAKE) --no-print-directory live-session LIVE_SESSION_VIEWER=1

live-display-headless: live-preflight $(LIVE_SERVER_DEP)
	@$(MAKE) --no-print-directory live-session LIVE_SESSION_VIEWER=0

# Keep the UNIX socket path short (sun_path is 108 bytes), unique and 0700.
live-session: live-preflight $(LIVE_SERVER_DEP)
	@set -eu; \
	private=""; stage=""; qpid=""; viewer_pid=""; \
	smp="$(LIVE_SMP)"; \
	while :; do case "$$smp" in 0?*) smp=$${smp#0};; *) break;; esac; done; \
	ram="$(LIVE_RAM)"; \
	case "$$ram" in \
	  [0-9]*[Kk]) ram_num=$${ram%?}; ram_unit=K;; \
	  [0-9]*[Mm]) ram_num=$${ram%?}; ram_unit=M;; \
	  [0-9]*[Gg]) ram_num=$${ram%?}; ram_unit=G;; \
	  [0-9]*) ram_num="$$ram"; ram_unit=;; \
	esac; \
	while :; do case "$$ram_num" in 0?*) ram_num=$${ram_num#0};; *) break;; esac; done; \
	ram="$$ram_num$$ram_unit"; \
	boot_timeout="$(LIVE_BOOT_TIMEOUT)"; \
	while :; do case "$$boot_timeout" in 0?*) boot_timeout=$${boot_timeout#0};; *) break;; esac; done; \
	child_running() { \
	  _pid="$$1"; \
	  kill -0 "$$_pid" 2>/dev/null || return 1; \
	  if [ -r "/proc/$$_pid/stat" ]; then \
	    IFS= read -r _stat < "/proc/$$_pid/stat" || return 1; \
	    _rest=$${_stat##*) }; \
	    _state=$${_rest%% *}; \
	    case "$$_state" in Z|X) return 1;; esac; \
	  fi; \
	  return 0; \
	}; \
	stop_child() { \
	  _pid="$$1"; _steps="$$2"; \
	  [ -n "$$_pid" ] || return 0; \
	  if child_running "$$_pid"; then \
	    kill -TERM "$$_pid" 2>/dev/null || true; \
	    _n=0; \
	    while child_running "$$_pid" && [ "$$_n" -lt "$$_steps" ]; do \
	      sleep 0.1; _n=$$((_n+1)); \
	    done; \
	    if child_running "$$_pid"; then kill -KILL "$$_pid" 2>/dev/null || true; fi; \
	  fi; \
	  wait "$$_pid" 2>/dev/null; \
	}; \
	cleanup() { \
	  _status=$$?; \
	  trap - EXIT INT TERM HUP; \
	  stop_child "$$viewer_pid" 20 >/dev/null 2>&1 || true; \
	  stop_child "$$qpid" 50 >/dev/null 2>&1 || true; \
	  [ -z "$$private" ] || rm -rf -- "$$private"; \
	  [ -z "$$stage" ] || rm -rf -- "$$stage"; \
	  exit "$$_status"; \
	}; \
	trap cleanup EXIT; \
	trap 'exit 130' INT; \
	trap 'exit 143' TERM; \
	trap 'exit 129' HUP; \
	private=$$(mktemp -d /tmp/lopix-live.XXXXXX); \
	chmod 700 "$$private"; \
	log="$$private/console.log"; \
	sock="$$private/display.sock"; \
	out="$(abspath $(LIVE_DIR))"; \
	mkdir -p -- "$$out"; \
	stage=$$(mktemp -d "$$out/.session.XXXXXXXX"); \
	chmod 700 "$$stage"; \
	$(MAKE) --no-print-directory live-package LIVE_PACKAGE_DIR="$$stage"; \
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
	if [ ! -f "$$stage/initramfs" ]; then \
	  echo "live: staged initramfs is missing" >&2; \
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
	  --ro-bind "$$stage/initramfs" /initramfs \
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
	  -smp $$smp -m $$ram \
	  -display vnc=unix:/run/live/display.sock \
	  -device virtio-gpu-pci,xres=1024,yres=768 \
	  -device virtio-keyboard-pci -device virtio-tablet-pci \
	  -nic none -monitor none -serial stdio \
	  -kernel /kernel -initrd /initramfs \
	  -append "console=ttyS0 panic=-1 loglevel=4"; \
	viewer_mode="$(LIVE_SESSION_VIEWER)"; \
	nice -n 10 "$$@" < /dev/null > "$$log" 2>&1 & \
	qpid=$$!; \
	limit=$$((boot_timeout * 10)); \
	ready=0; \
	n=0; \
	while [ "$$n" -lt "$$limit" ]; do \
	  if grep -q '^LOPIX_LIVE_READY' "$$log" 2>/dev/null; then ready=1; break; fi; \
	  if grep -q '^LOPIX_LIVE_FAIL' "$$log" 2>/dev/null; then break; fi; \
	  if ! child_running "$$qpid"; then break; fi; \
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
	if [ "$$viewer_mode" = "0" ]; then \
	  printf '%s\n' "$$sock"; \
	  while child_running "$$qpid"; do sleep 0.2; done; \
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
	test -x "$(LIVE_VIEWER)" || \
	  { echo "live: viewer $(LIVE_VIEWER) is missing" >&2; exit 1; }; \
	"$(LIVE_VIEWER)" "$$sock" & \
	viewer_pid=$$!; \
	set +e; wait "$$viewer_pid"; vstatus=$$?; set -e; \
	viewer_pid=""; \
	sleep 0.1; \
	if child_running "$$qpid"; then qalive=1; else qalive=0; fi; \
	set +e; stop_child "$$qpid" 50; qstatus=$$?; set -e; \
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
