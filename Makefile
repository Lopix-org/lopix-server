# Override FICSHC and FICSH_ROOT for other installations.
FICSH_ROOT ?= $(HOME)/Desktop/FicshScript
FICSHC ?= $(if $(wildcard $(FICSH_ROOT)/build/ficshc),$(FICSH_ROOT)/build/ficshc,ficshc)
FLAGS ?= -O2 --memory=fast
GPU_FLAGS ?= --gpu=vulkan:1.4,vulkan:1.3,vulkan:1.2 --gpu-trap=off
COMPILE = $(FICSHC) -I src -I tests -I . -I $(FICSH_ROOT) $(GPU_FLAGS) $(FLAGS)
# Keep old binaries out of a build made with a different toolchain or GPU set.
FLAGS_USED := build/flags
MEMORY_AUDIT = --mem-warnings-as-errors --mem-strict-static -Wmem-unchecked-alloc
SOURCES := $(shell find src -type f -name '*.fsc' -o -name '*.frag')
BINARY := build/lopix-server

.PHONY: all check clean FORCE
all: $(BINARY)

build:
	mkdir -p build

FORCE:

$(FLAGS_USED): FORCE | build
	@set -eu; \
	version=$$($(FICSHC) --version 2>&1); \
	case "$$version" in "ficshc 26.3.4.2 "*) ;; \
	    *) echo "Need FicshScript 26.3.4.2 with matching std. Found $$version" >&2; exit 1;; esac; \
	grep -q '^struct GfxReadback ' "$(FICSH_ROOT)/std/gfx.fsc" || \
	    { echo "Set FICSH_ROOT to the 26.3.4.2 kit with GfxReadback." >&2; exit 1; }; \
	tmp=$@.$$$$; trap 'rm -f "$$tmp"' EXIT; \
	printf '%s\n' "$$version" "$(COMPILE)" >"$$tmp"; \
	cmp -s "$$tmp" $@ || mv -f "$$tmp" $@

$(BINARY): $(SOURCES) VERSION Makefile $(FLAGS_USED) | build
	$(COMPILE) src/main.fsc -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

check: $(FLAGS_USED)
	$(COMPILE) --check $(MEMORY_AUDIT) src/main.fsc
	$(COMPILE) --check $(MEMORY_AUDIT) tests/display_check.fsc

clean:
	rm -rf build

UNIT_NAMES := draw arc_cases prop_cases color_cases window_cases input_cases shm_cases render_cases xi_cases regions_cases fixes_cases cursor_cases monitor_cases composite_cases sync_cases present_cases frameclock_cases timeline_cases dri3_cases glx_cases native_input_cases scanout_cases saver_cases platform_cases xkb_cases transfer_cases vidmode_cases session_cases layout_cases xres_cases transport_cases first_frame_cases
UNIT_NAMES += paint_cases
UNIT_NAMES += visible_cases
UNIT_NAMES += line_cases
UNIT_NAMES += host_switch_cases
UNIT_NAMES += host_pointer_cases
UNIT_NAMES += direct_cases
UNIT_NAMES += output_color_cases
UNIT_NAMES += dpms_cases
UNIT_NAMES += accessx_cases
UNIT_NAMES += frozen_cases
UNIT_NAMES += metrics_cases
UNIT_NAMES += present_job_cases
UNIT_NAMES += present_wait_cases
UNIT_NAMES += image_cases
UNIT_NAMES += renderer_cases
UNIT_NAMES += touch_cases
UNIT_NAMES += gesture_cases
UNIT_NAMES += barrier_cases
UNIT_NAMES += pen_cases
UNIT_NAMES += libinput_prop_cases
UNIT_NAMES += console_cases
UNIT_NAMES += record_cases
UNIT_NAMES += scene_cases
UNIT_NAMES += card_cases
UNIT_BINS := $(addprefix build/test-,$(UNIT_NAMES))

build/test-live: tests/xi_live.fsc tests/render_live.fsc tests/nested_live.fsc tests/nested_sparse.fsc tests/nested_pointer.fsc tests/composite_live.fsc tests/sync_live.fsc tests/present_live.fsc tests/vulkan_live.fsc tests/glx_live.fsc tests/dri3_live.fsc tests/wm_live.fsc tests/sdl_live.fsc tests/clipboard_live.fsc tests/egl_live.fsc tests/xkb_live.fsc tests/vidmode_live.fsc tests/session_live.fsc tests/fixes_live.fsc tests/saver_live.fsc tests/xres_live.fsc
build/test-live: tests/damage_live.fsc
build/test-live: tests/dpms_live.fsc
build/test-live: tests/thaw_live.fsc
build/test-live: tests/crowd_live.fsc
build/test-crowd_measure: tests/crowd_live.fsc tests/process_stats.fsc
build/test-draw build/test-arc_cases build/test-regions_cases build/test-dri3_cases: tests/paint_kit.fsc
build/test-metrics_cases: tests/metrics_report.fsc
build/test-visible_cases build/test-image_cases build/test-renderer_cases build/test-gles_cases build/test-vk_cases build/test-stream_cases: tests/picture_script.fsc
build/test-renderer_cases build/test-gles_cases build/test-vk_cases build/test-stream_cases: tests/fake_renderer.fsc tests/render_pair.fsc
build/test-present_metrics: tests/metrics_report.fsc tests/present_live.fsc
build/test-scene_cases: tests/picture_script.fsc
build/test-paint_cases: tests/damage_visibility.fsc tests/fake_renderer.fsc
build/test-scanout_cases: tests/scanout_schedule.fsc
build/test-nested_repeat: tests/app_display.fsc tests/clipboard_live.fsc
build/test-nested_sdl: tests/app_display.fsc tests/clipboard_live.fsc
build/test-allow_events_live: tests/app_display.fsc tests/clipboard_live.fsc
build/test-replay_live: tests/app_display.fsc tests/clipboard_live.fsc
build/test-native_input_cases: tests/frozen_motion.fsc tests/scripted_input.fsc
build/test-touch_cases build/test-gesture_cases build/test-barrier_cases build/test-pen_cases build/test-libinput_prop_cases: tests/touch_kit.fsc
build/test-devices_live: tests/input_rig.fsc
# Check the native reader's ownership transfers and teardown in the
# scripted server. Ficsh's fast heap counters can report outstanding
# allocations after even an empty thread has been joined.
build/test-input_server: private FLAGS := $(subst --memory=fast,--memory=strict --sanitize=tsan,$(FLAGS))
build/test-input_server: tests/fake_renderer.fsc
build/test-input_server build/test-pen_cases build/test-libinput_prop_cases: tests/scripted_input.fsc
build/test-accessx_live: tests/app_display.fsc tests/clipboard_live.fsc
build/test-xi_keys_live: tests/app_display.fsc tests/clipboard_live.fsc
build/test-xi_pointer_live: tests/app_display.fsc tests/clipboard_live.fsc
build/test-xi_replay_live: tests/app_display.fsc tests/clipboard_live.fsc

build/test-two_outputs_live: tests/clipboard_live.fsc tests/vkms/timing.fsc tests/present_live.fsc
build/test-live build/test-modes_live: tests/vkms/timing.fsc tests/present_live.fsc
build/test-modes_live: tests/app_display.fsc tests/clipboard_live.fsc tests/vidmode_live.fsc
build/test-fullscreen_live: tests/fullscreen_wm.fsc tests/wm_live.fsc tests/sdl_live.fsc tests/clipboard_live.fsc tests/app_display.fsc
MODE_CLIENTS = build/test-modes_live build/test-fullscreen_live

build/test-%: tests/%.fsc $(SOURCES) VERSION Makefile $(FLAGS_USED) | build
	$(COMPILE) --mem-warnings-as-errors $< -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

RENDER_NODE ?=
RENDER_ARG = $(if $(RENDER_NODE),--render-node "$(RENDER_NODE)")

# DPMS through the KMS code with a stand-in for libdrm and no DRM device.
.PHONY: test-power-kms
build/drm-stand-in.so: tests/drm_stand_in.fsc tests/drm_stand_state.fsc Makefile $(FLAGS_USED) | build
	$(COMPILE) --shared $< -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@
build/test-power_kms: tests/drm_stand_state.fsc
test-power-kms: build/test-power_kms build/drm-stand-in.so
	@echo "build/test-power_kms"; $(SOFTWARE_SESSION) env LD_PRELOAD=/work/build/drm-stand-in.so timeout 20 build/test-power_kms

# Late, lost, refused and doubled page flips through the same stand-in.
.PHONY: test-flip-script
build/test-flip_cases: tests/beside_cases.fsc tests/release_cases.fsc tests/state_cases.fsc tests/flip_script.fsc tests/drm_stand_state.fsc
test-flip-script: build/test-flip_cases build/drm-stand-in.so
	@echo "build/test-flip_cases"; $(SOFTWARE_SESSION) env LD_PRELOAD=/work/build/drm-stand-in.so timeout 30 build/test-flip_cases

# Taking a card, changing outputs and giving it back, by atomic commits and by
# the old calls, with a refusal at every step.
.PHONY: test-atomic
build/test-atomic_cases build/test-heads_cases: tests/drm_stand_state.fsc tests/card_stage.fsc
test-atomic: build/test-atomic_cases build/drm-stand-in.so
	@echo "build/test-atomic_cases"; $(SOFTWARE_SESSION) env LD_PRELOAD=/work/build/drm-stand-in.so timeout 30 build/test-atomic_cases

# Three monitors on such a card, also with too few CRTCs for them.
.PHONY: test-heads
test-heads: build/test-heads_cases build/drm-stand-in.so
	@echo "build/test-heads_cases"; $(SOFTWARE_SESSION) env LD_PRELOAD=/work/build/drm-stand-in.so timeout 30 build/test-heads_cases

# Color profiles. The test makes one with Little CMS, which is optional.
.PHONY: test-icc
test-software: test-icc
test-icc: $(if $(wildcard /usr/lib/liblcms2.so.2 /usr/lib64/liblcms2.so.2 /usr/lib/*/liblcms2.so.2),build/test-icc_cases)
	@$(if $^,echo "$<"; $(SOFTWARE_SESSION) timeout 30 $<,echo "test-icc: SKIPPED, Little CMS (liblcms2.so.2) is not installed")

# RandR 1.6 DRM leases and non-desktop outputs on the stand-in card.
.PHONY: test-lease
build/test-lease_cases: tests/drm_stand_state.fsc tests/card_stage.fsc
test-lease: build/test-lease_cases build/drm-stand-in.so
	@echo "build/test-lease_cases"; $(SOFTWARE_SESSION) env LD_PRELOAD=/work/build/drm-stand-in.so timeout 30 build/test-lease_cases

# Outputs that the renderer paints, compared with the processor's pictures, and
# what a monitor shows when a commit, a flip or the device fails.
.PHONY: test-plates
build/test-plate_cases: tests/drm_stand_state.fsc tests/card_stage.fsc tests/picture_script.fsc
test-plates: build/test-plate_cases build/drm-stand-in.so
	@echo "build/test-plate_cases"; list=; for part in 1 2 3 4 5 6 7 8 9 a b c; do \
	    $(SOFTWARE_SESSION) env LD_PRELOAD=/work/build/drm-stand-in.so timeout 60 build/test-plate_cases $$part & list="$$list $$!"; done; \
	    bad=0; for one in $$list; do wait $$one || bad=1; done; exit $$bad

# Outputs that the processor paints in parts, compared with whole pictures.
.PHONY: test-parts
build/test-parts_cases: tests/plate_cases.fsc tests/drm_stand_state.fsc tests/card_stage.fsc tests/picture_script.fsc
test-parts: build/test-parts_cases build/drm-stand-in.so
	@echo "build/test-parts_cases"; list=; for part in 1 2 3 4 5 6 7 8 9 a b c d e; do \
	    $(SOFTWARE_SESSION) env LD_PRELOAD=/work/build/drm-stand-in.so timeout 60 build/test-parts_cases $$part & list="$$list $$!"; done; \
	    bad=0; for one in $$list; do wait $$one || bad=1; done; exit $$bad

# Pictures that clients read: with the renderer, and of a game that the monitor
# shows by itself.
.PHONY: test-picture
build/test-picture_card: tests/plate_cases.fsc tests/drm_stand_state.fsc tests/card_stage.fsc tests/picture_script.fsc
test-picture: build/test-picture_card build/drm-stand-in.so
	@echo "build/test-picture_card"; list=; for part in 1 2 3 4; do \
	    $(SOFTWARE_SESSION) env LD_PRELOAD=/work/build/drm-stand-in.so timeout 90 build/test-picture_card $$part & list="$$list $$!"; done; \
	    bad=0; for one in $$list; do wait $$one || bad=1; done; exit $$bad

# The same from outside.
build/test-picture_live: tests/present_live.fsc tests/metrics_report.fsc tests/process_stats.fsc
.PHONY: picture-live picture-measure
picture-live: $(BINARY) build/test-picture_live
	@echo "build/test-picture_live"; list=; for renderer in cpu gles vulkan; do \
	    $(SOFTWARE_SESSION) timeout 60 build/test-picture_live check $$renderer & list="$$list $$!"; done; \
	    bad=0; for one in $$list; do wait $$one || bad=1; done; exit $$bad

test-software: picture-live

# The RECORD extension, by programs that have libXtst alone.
.PHONY: record-live
build/test-record_live: tests/picture_live.fsc tests/present_live.fsc tests/metrics_report.fsc tests/process_stats.fsc
record-live: $(BINARY) build/test-record_live
	@echo "build/test-record_live"; $(SOFTWARE_SESSION) timeout 60 build/test-record_live

test-software: record-live

# The lock and the socket of a display number after a crash and beside living servers.
.PHONY: display-claim
display-claim: $(BINARY) build/test-display_claim_live
	@echo "build/test-display_claim_live"; $(SOFTWARE_SESSION) timeout 60 build/test-display_claim_live

test-software: display-claim

# Asynchronous grabs and the freeze of the same client's other grab, beside Xvfb.
.PHONY: async-grab
async-grab: $(BINARY) build/test-async_grab_live
	@echo "build/test-async_grab_live"; $(SOFTWARE_SESSION) timeout 45 build/test-async_grab_live

test-software: async-grab

# Who hears of crossings when a grab starts and ends, beside Xvfb.
.PHONY: grab-crossing
grab-crossing: $(BINARY) build/test-grab_crossing_live
	@echo "build/test-grab_crossing_live"; $(SOFTWARE_SESSION) timeout 45 build/test-grab_crossing_live

test-software: grab-crossing

# What the server writes when it crashes.
.PHONY: crash-live
crash-live: $(BINARY) build/test-crash_live
	@echo "build/test-crash_live"; $(SOFTWARE_SESSION) timeout 30 build/test-crash_live

test-software: crash-live

# What 60 pictures a second cost, beside Xvfb and an older server: OLD_SERVER=PATH.
# About a minute for each size.
PICTURE_SIZES ?= "1920 1080" "3840 2160"
PICTURE_SERVERS ?= "build/lopix-server cpu" "build/lopix-server gles" "/usr/bin/Xvfb xvfb" $(if $(OLD_SERVER),"build/old-server cpu" "build/old-server gles")
picture-measure: SOFTWARE_FIXTURES = $(if $(OLD_SERVER),--ro-bind "$(OLD_SERVER)" /work/build/old-server)
picture-measure: $(BINARY) build/test-picture_live
	@set -e; for size in $(PICTURE_SIZES); do for one in $(PICTURE_SERVERS); do \
	    $(SOFTWARE_SESSION) timeout 120 build/test-picture_live measure $$one $$size; done; done

.PHONY: test integration
# The same computer without its graphics card.
NO_CARD = bwrap --dev-bind / / --dev /dev --die-with-parent --
test: check $(UNIT_BINS)
	@set -e; for binary in $(UNIT_BINS); do echo "$$binary"; $(NO_CARD) "$$binary"; done

integration: $(BINARY) build/test-live build/test-wire_client build/test-layout_live build/test-groups_live
	timeout 30 build/test-live $(RENDER_ARG)
	timeout 30 build/test-layout_live
	timeout 30 build/test-groups_live

# A private /dev keeps automatic render-node discovery out of software CI.
# Export just the test executables into a writable, disposable build directory.
SOFTWARE_SESSION = bwrap --unshare-all --die-with-parent --new-session --clearenv \
	--ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/bin /bin \
	--symlink usr/lib /lib --symlink usr/lib64 /lib64 --dev /dev --proc /proc \
	--tmpfs /tmp --perms 1777 --dir /tmp/.X11-unix --setenv PATH /usr/bin:/bin --setenv HOME /tmp --setenv LANG C.UTF-8 \
	--setenv LIBGL_ALWAYS_SOFTWARE 1 --tmpfs /work --dir /work/build \
	$(foreach bin,$(filter build/%,$^),--ro-bind "$(CURDIR)/$(bin)" /work/$(bin)) \
	$(SOFTWARE_FIXTURES) --chdir /work --

.PHONY: test-software applications-software virtual-modes two-outputs accessx present-metrics
# One known frame from an independent client against --metrics-v1.
present-metrics: $(BINARY) build/test-present_metrics
	@echo "build/test-present_metrics"; $(SOFTWARE_SESSION) timeout 45 build/test-present_metrics

test-software: present-metrics

# Drawing with OpenGL ES in Mesa's software driver, compared with the processor.
.PHONY: gles-software
gles-software: $(BINARY) build/test-gles_cases build/test-stream_cases
	@echo "build/test-gles_cases"; $(SOFTWARE_SESSION) timeout 60 build/test-gles_cases
	@echo "build/test-stream_cases"; list=; for part in 1 2 3 4 6 7; do \
	    $(SOFTWARE_SESSION) timeout 90 build/test-stream_cases $$part & list="$$list $$!"; done; \
	    for one in $$list; do wait $$one || exit 1; done
	@$(SOFTWARE_SESSION) env __EGL_VENDOR_LIBRARY_FILENAMES=/dev/null timeout 20 build/test-gles_cases no-driver
	@$(SOFTWARE_SESSION) timeout 5 $(BINARY) :9 --headless --software --renderer=fast > /dev/null 2>&1; \
	    test $$? = 2 || { echo "an unknown --renderer has to be refused"; exit 1; }

test-software: gles-software

# Drawing with native Vulkan in Mesa's Lavapipe software driver, compared with the processor.
.PHONY: vulkan-software
vulkan-software: $(BINARY) build/test-vk_cases build/test-stream_cases build/test-plate_cases build/test-picture_card build/drm-stand-in.so
	@echo "build/test-vk_cases"; $(SOFTWARE_SESSION) timeout 60 build/test-vk_cases
	@echo "build/test-stream_cases (vulkan)"; list=; for part in 1 2 3 4 6 7; do \
	    $(SOFTWARE_SESSION) env LOPIX_TEST_RENDERER=vulkan timeout 90 build/test-stream_cases $$part & list="$$list $$!"; done; \
	    bad=0; for one in $$list; do wait $$one || bad=1; done; exit $$bad
	@echo "build/test-plate_cases (vulkan)"; list=; for part in 1 2 3 4 5 6 7 8 9 a b c; do \
	    $(SOFTWARE_SESSION) env LOPIX_TEST_RENDERER=vulkan LD_PRELOAD=/work/build/drm-stand-in.so timeout 60 build/test-plate_cases $$part & list="$$list $$!"; done; \
	    bad=0; for one in $$list; do wait $$one || bad=1; done; exit $$bad
	@echo "build/test-picture_card (vulkan)"; list=; for part in 1 2 3 4; do \
	    $(SOFTWARE_SESSION) env LOPIX_TEST_RENDERER=vulkan LD_PRELOAD=/work/build/drm-stand-in.so timeout 90 build/test-picture_card $$part & list="$$list $$!"; done; \
	    bad=0; for one in $$list; do wait $$one || bad=1; done; exit $$bad
	@$(SOFTWARE_SESSION) env VK_DRIVER_FILES=/dev/null timeout 20 build/test-vk_cases no-driver

test-software: vulkan-software

# DANGER: OpenGL ES and buffers on a real graphics card. The driver or the card can hang
# from this and take the computer down. Save everything first. One step in each run, in
# this order. Nothing is on the screen:
#   make gpu-check RENDER_NODE=/dev/dri/renderD128 I_ACCEPT_THE_CARD_MAY_HANG=1 STEP=import
# build/gpu-check/steps.log has a line on the disk before everything that could hang.
# Only this render node is there, neither a display node nor the user's session.
RENDER_NODE ?=
STEP ?=
I_ACCEPT_THE_CARD_MAY_HANG ?=
GPU_RENDERER ?= gles
GPU_SECONDS ?= 20
GPU_STEPS = import timeline draw-1 draw-2 draw-3 draw-4 screens layouts copy window frames
GPU_LOG = build/gpu-check/steps.log
GPU_RUN = /tmp/gpu_check /tmp/lopix-server "$(RENDER_NODE)" $(STEP) $(GPU_SECONDS)
ifneq ($(filter draw-% screens,$(STEP)),)
GPU_RUN = /tmp/stream_cases $(patsubst draw-%,%,$(subst screens,5,$(STEP))) card "$(RENDER_NODE)"
endif
ifneq ($(filter import timeline,$(STEP)),)
GPU_RUN = /tmp/$(STEP)
endif
.PHONY: gpu-check
ifeq ($(I_ACCEPT_THE_CARD_MAY_HANG)$(words $(STEP))$(filter $(STEP),$(GPU_STEPS)),11$(STEP))
gpu-check: $(BINARY) build/test-gpu_check build/test-stream_cases build/test-dri3_cases build/test-timeline_cases
	@test -c "$(RENDER_NODE)" || { echo "Name the graphics card, for example RENDER_NODE=/dev/dri/renderD128"; exit 2; }
	@mkdir -p build/gpu-check; touch $(GPU_LOG)
	@if tail -n 1 $(GPU_LOG) | grep -q '^  \| begins'; then echo "The run before this one did not end. Its last line:"; tail -n 1 $(GPU_LOG); fi
	@echo "$$(date '+%F %T') $(STEP) ($(GPU_RENDERER)) begins, $(RENDER_NODE)" >> $(GPU_LOG); sync $(GPU_LOG) build/gpu-check
	@bwrap --unshare-all --die-with-parent --new-session --clearenv --ro-bind /usr /usr --ro-bind /etc /etc \
	    --symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib64 /lib64 --ro-bind /sys /sys --proc /proc \
	    --dev /dev --dev-bind "$(RENDER_NODE)" "$(RENDER_NODE)" --tmpfs /tmp --perms 1777 --dir /tmp/.X11-unix \
	    --setenv PATH /usr/bin --setenv HOME /tmp --setenv LOPIX_TEST_RENDERER "$(GPU_RENDERER)" --bind "$(CURDIR)/build/gpu-check" /log --ro-bind "$(CURDIR)/$(BINARY)" /tmp/lopix-server \
	    --ro-bind "$(CURDIR)/build/test-gpu_check" /tmp/gpu_check --ro-bind "$(CURDIR)/build/test-stream_cases" /tmp/stream_cases \
	    --ro-bind "$(CURDIR)/build/test-dri3_cases" /tmp/import --ro-bind "$(CURDIR)/build/test-timeline_cases" /tmp/timeline \
	    --setenv I_ACCEPT_THE_CARD_MAY_HANG 1 timeout -k 10 90 $(GPU_RUN); code=$$?; \
	    echo "$$(date '+%F %T') $(STEP) ($(GPU_RENDERER)) ended, exit $$code" >> $(GPU_LOG); sync $(GPU_LOG); exit $$code
else
gpu-check:
	@echo "This can hang the graphics card and take the computer down."
	@echo "It runs only with I_ACCEPT_THE_CARD_MAY_HANG=1, RENDER_NODE=/dev/dri/... and one STEP of: $(GPU_STEPS)"
	@exit 2
endif

# What lopix-composite with shadows and blur makes the server draw, from a copy
# of the source with counters. Measures, checks nothing, about a minute.
LOPIX_COMPOSITE ?= $(abspath ../lopix-composite/build/lopix-composite)
PAINT_BLUR ?= 10
PAINT_CASES ?= "1920 1080 1" "3840 2160 2"
.PHONY: paint-cost
build/lopix-server-probe: $(SOURCES) tests/paint_probe.patch VERSION Makefile $(FLAGS_USED) | build
	rm -rf build/probe && mkdir -p build/probe && cp -r src VERSION build/probe/
	patch -s -d build/probe/src -p1 < tests/paint_probe.patch
	cd build/probe && $(FICSHC) -I src -I $(FICSH_ROOT) $(GPU_FLAGS) $(FLAGS) src/main.fsc -o ../lopix-server-probe
build/test-paint_cost: tests/present_live.fsc
paint-cost: SOFTWARE_FIXTURES = --ro-bind "$(LOPIX_COMPOSITE)" /work/build/lopix-composite --ro-bind "$(CURDIR)/tests/paint_cost.sh" /work/paint_cost.sh
paint-cost: build/lopix-server-probe build/test-paint_cost
	@$(SOFTWARE_SESSION) sh paint_cost.sh $(PAINT_BLUR) $(PAINT_CASES)

# The same scene on two pairs of server and compositor. Every picture has to be
# the same. Give the older pair as OLD_SERVER= and OLD_COMPOSITE=.
PAINT_SAME := $(addprefix paint-same-,nested-18-10 nested-0-0 nested-24-0 nested-none-0 two-18-10)
.PHONY: paint-same $(PAINT_SAME)
OLD_COMPOSITE ?= $(LOPIX_COMPOSITE)
build/test-paint_same: tests/present_live.fsc
paint-same: $(PAINT_SAME)
$(PAINT_SAME): SOFTWARE_FIXTURES = --ro-bind "$(CURDIR)/tests/paint_same.sh" /work/paint_same.sh
$(PAINT_SAME): $(BINARY) build/test-paint_same
	@test -x "$(OLD_SERVER)" || { echo "paint-same needs OLD_SERVER="; exit 2; }
	@set -- $(subst -, ,$(@:paint-same-%=%)); \
	$(patsubst %--,%,$(SOFTWARE_SESSION)) --ro-bind "$(OLD_SERVER)" /work/build/lopix-server --ro-bind "$(OLD_COMPOSITE)" /work/build/lopix-composite -- \
	    sh paint_same.sh $$@ > build/$@.old & old=$$!; \
	set -- $(subst -, ,$(@:paint-same-%=%)); \
	$(patsubst %--,%,$(SOFTWARE_SESSION)) --ro-bind "$(LOPIX_COMPOSITE)" /work/build/lopix-composite -- sh paint_same.sh $$@ > build/$@.new; new=$$?; \
	wait $$old && [ $$new = 0 ] || { echo "$@: a run failed"; tail -3 build/$@.old build/$@.new; exit 1; }; \
	grep -v ^moving build/$@.old > build/$@.old.steps; grep -v ^moving build/$@.new > build/$@.new.steps; \
	diff build/$@.old.steps build/$@.new.steps && echo "$@: $$(wc -l < build/$@.new.steps) pictures are the same"; same=$$?; \
	grep -h ^moving build/$@.old | sed 's/^/  old /'; grep -h ^moving build/$@.new | sed 's/^/  new /'; exit $$same

# How long requests take on this server and on Xvfb, alone, beside a client that
# draws all the time, and with lopix-composite. Measures, checks nothing, and is
# part of no test run. COMPARE_CASE="lines" runs the cases with that in the name,
# OLD_SERVER=PATH adds an older server.
.PHONY: compare
COMPARE_ROUNDS ?= 3
COMPARE_WAYS ?= alone busy composite
COMPARE_CASE ?=
# Processors for the server, the client and the program beside them.
COMPARE_CPUS ?= 5 4 3
build/test-compare: tests/present_live.fsc
compare: SOFTWARE_FIXTURES = --ro-bind "$(LOPIX_COMPOSITE)" /work/build/lopix-composite --ro-bind "$(CURDIR)/tests/compare.sh" /work/compare.sh \
	--setenv COMPARE_WAYS "$(COMPARE_WAYS)" --setenv COMPARE_LOG "$(COMPARE_LOG)" $(if $(OLD_SERVER),--ro-bind "$(OLD_SERVER)" /work/build/old-server)
compare: $(BINARY) build/test-compare
	@$(SOFTWARE_SESSION) sh compare.sh $(COMPARE_ROUNDS) "$(COMPARE_CPUS)" "$(COMPARE_CASE)"

# What becomes of the picture of a window with a name, here and on Xvfb.
.PHONY: storage-live
storage-live: SOFTWARE_FIXTURES = --ro-bind "$(CURDIR)/tests/storage.sh" /work/storage.sh
storage-live: $(BINARY) build/test-storage_live
	@echo "build/test-storage_live"; $(SOFTWARE_SESSION) sh storage.sh

test-software: storage-live

# Two headless outputs from --output, and the refusals of bad values.
two-outputs: $(BINARY) build/test-two_outputs_live
	@$(SOFTWARE_SESSION) timeout 45 build/test-two_outputs_live

# Slow, bounce and sticky keys: the rules, then a real server and its timer.
accessx: $(BINARY) build/test-accessx_cases build/test-accessx_live
	$(SOFTWARE_SESSION) timeout 45 build/test-accessx_cases
	$(SOFTWARE_SESSION) timeout 45 build/test-accessx_live

# Touchscreens, gestures and tablets, from scripted libinput events to the
# libraries applications use. No input device is opened.
.PHONY: input-devices
INPUT_CLIENTS = xi mouse gtk qt sdl props
input-devices: build/test-input_server build/test-devices_live
	@set -e; for client in $(INPUT_CLIENTS); do echo "build/test-devices_live $$client"; \
	    $(SOFTWARE_SESSION) timeout 60 build/test-devices_live $$client; done

test-software: input-devices

# Chromium consults both XInput inventories before enabling CSS hover.
.PHONY: browser-hover
build/test-browser_live: tests/input_rig.fsc
browser-hover: build/test-input_server build/test-browser_live
	@$(SOFTWARE_SESSION) timeout 45 build/test-browser_live --hover

applications-software: browser-hover

virtual-modes: $(BINARY) $(MODE_CLIENTS)
	@set -e; for binary in $(MODE_CLIENTS); do $(SOFTWARE_SESSION) timeout 35 "$$binary"; done

test-software: test-power-kms test-flip-script test-atomic test-heads test-lease test-plates test-parts test-picture
test-software: check $(UNIT_BINS) $(BINARY) build/test-live build/test-wire_client build/test-layout_live build/test-layout_split_live build/test-groups_live build/test-refresh_live build/test-two_outputs_live build/test-nested_repeat build/test-nested_sdl build/test-allow_events_live build/test-replay_live build/test-xi_keys_live build/test-accessx_live build/test-xi_pointer_live build/test-xi_replay_live $(MODE_CLIENTS)
	@$(SOFTWARE_SESSION) timeout 10 build/test-refresh_live 59.94
	@$(SOFTWARE_SESSION) timeout 10 build/test-refresh_live 144
	@echo "build/test-two_outputs_live"; $(SOFTWARE_SESSION) timeout 45 build/test-two_outputs_live
	@set -e; for binary in $(UNIT_BINS) build/test-live build/test-layout_live build/test-groups_live build/test-xi_keys_live build/test-accessx_live $(MODE_CLIENTS); do \
	    echo "$$binary"; $(SOFTWARE_SESSION) timeout 45 "$$binary"; done
	@echo "build/test-layout_split_live"; $(SOFTWARE_SESSION) timeout 30 build/test-layout_split_live
	@echo "build/test-nested_repeat"; $(SOFTWARE_SESSION) timeout 45 build/test-nested_repeat
	@echo "build/test-nested_sdl"; $(SOFTWARE_SESSION) timeout 45 build/test-nested_sdl
	@echo "build/test-allow_events_live"; $(SOFTWARE_SESSION) timeout 45 build/test-allow_events_live
	@echo "build/test-replay_live"; $(SOFTWARE_SESSION) timeout 45 build/test-replay_live
	@echo "build/test-xi_pointer_live"; $(SOFTWARE_SESSION) timeout 45 build/test-xi_pointer_live
	@echo "build/test-xi_replay_live"; $(SOFTWARE_SESSION) timeout 60 build/test-xi_replay_live

applications-software: $(BINARY) build/test-toolkit_live build/test-xdnd_live build/test-browser_live build/test-electron_live build/test-wine_live
	@set -e; for client in toolkit_live xdnd_live 'browser_live firefox' 'browser_live chromium' electron_live wine_live; do \
	    echo "$$client"; $(SOFTWARE_SESSION) timeout 75 build/test-$$client; done

# Arch's zen-browser launcher uses /opt, outside the normal /usr test image.
.PHONY: zen-software
ZEN_ROOT ?= /opt/zen-browser-bin
zen-software: private SOFTWARE_FIXTURES = --ro-bind "$(ZEN_ROOT)" /opt/zen-browser-bin
zen-software: $(BINARY) build/test-browser_live
	@test -x /usr/bin/zen-browser && test -x "$(ZEN_ROOT)/zen-bin"
	@$(SOFTWARE_SESSION) timeout 50 build/test-browser_live zen

# Opt-in video check with ffmpeg-generated local fixtures inside the namespace.
.PHONY: zen-media
zen-media: private SOFTWARE_FIXTURES = --ro-bind "$(ZEN_ROOT)" /opt/zen-browser-bin
zen-media: $(BINARY) build/test-zen_media
	@test -x /usr/bin/zen-browser && test -x "$(ZEN_ROOT)/zen-bin" && test -x /usr/bin/ffmpeg
	@$(SOFTWARE_SESSION) timeout 100 build/test-zen_media

build/test-zen_media: tests/app_display.fsc tests/clipboard_live.fsc

build/test-scroll_live build/test-browser_live: tests/browser_app.fsc
build/test-browser_live: tests/focus_replay.fsc
build/test-scroll_live: tests/scroll_alpha.fsc
.PHONY: nested-scroll browser-replay preview-scroll composited-scroll alpha-scroll framed-scroll
SCROLL_APPS ?= chromium firefox $(if $(wildcard $(ZEN_ROOT)/zen-bin),zen)
nested-scroll: private SOFTWARE_FIXTURES = $(if $(filter zen,$(SCROLL_APPS)),--ro-bind "$(ZEN_ROOT)" /opt/zen-browser-bin)
nested-scroll: $(BINARY) build/test-scroll_live
	@set -e; for app in $(SCROLL_APPS); do \
	    echo "Nested browser $$app"; $(SOFTWARE_SESSION) timeout 50 build/test-scroll_live "$$app"; done

# Opt-in click-to-focus replay check in private software sessions.
browser-replay: private SOFTWARE_FIXTURES = $(if $(filter zen,$(SCROLL_APPS)),--ro-bind "$(ZEN_ROOT)" /opt/zen-browser-bin)
browser-replay: $(BINARY) build/test-browser_live
	@set -e; for app in $(SCROLL_APPS); do \
	    echo "Focus replay browser $$app"; $(SOFTWARE_SESSION) timeout 50 build/test-browser_live "$$app" --focus-replay; done

JWM_BIN ?= /usr/bin/jwm
XCOMPMGR ?= /usr/bin/xcompmgr
PREVIEW_HZ ?= 60
JWM_CHROMIUM_UNFRAMED ?= 0
ifneq ($(filter composited-scroll,$(MAKECMDGOALS)),)
ifneq ($(JWM_CHROMIUM_UNFRAMED),0)
ifneq ($(JWM_CHROMIUM_UNFRAMED),1)
ifneq ($(JWM_CHROMIUM_UNFRAMED),)
$(error JWM_CHROMIUM_UNFRAMED must be 0 or 1 or omitted)
endif
endif
endif
endif
preview-scroll: private SOFTWARE_FIXTURES = --ro-bind "$(abspath $(JWM_BIN))" /fixtures/jwm $(if $(filter zen,$(SCROLL_APPS)),--ro-bind "$(ZEN_ROOT)" /opt/zen-browser-bin)
preview-scroll: $(BINARY) build/test-scroll_live
	@test -x "$(JWM_BIN)" || { echo "Set JWM_BIN to the path of a JWM executable"; exit 1; }
	@set -e; for app in $(SCROLL_APPS); do \
	    echo "Preview browser $$app at $(PREVIEW_HZ) Hz"; $(SOFTWARE_SESSION) timeout 55 build/test-scroll_live "$$app" --preview "$(PREVIEW_HZ)"; done

composited-scroll: private SOFTWARE_FIXTURES = --ro-bind "$(abspath $(JWM_BIN))" /fixtures/jwm --ro-bind "$(abspath $(XCOMPMGR))" /fixtures/xcompmgr $(if $(filter zen,$(SCROLL_APPS)),--ro-bind "$(ZEN_ROOT)" /opt/zen-browser-bin)
composited-scroll: $(BINARY) build/test-scroll_live
	@test -x "$(JWM_BIN)" || { echo "Set JWM_BIN to the path of a JWM executable"; exit 1; }
	@test -x "$(XCOMPMGR)" || { echo "Set XCOMPMGR to the path of an xcompmgr executable"; exit 1; }
	@set -e; unframed='$(JWM_CHROMIUM_UNFRAMED)'; \
	  case "$$unframed" in ''|0|1) ;; *) echo "JWM_CHROMIUM_UNFRAMED must be 0 or 1 or omitted"; exit 1;; esac; \
	  for app in $(SCROLL_APPS); do \
	    echo "Composited preview browser $$app at $(PREVIEW_HZ) Hz"; \
	    flag=; if [ "$$unframed" = 1 ]; then flag=--chromium-unframed; fi; \
	    $(SOFTWARE_SESSION) timeout 55 build/test-scroll_live "$$app" --preview "$(PREVIEW_HZ)" --composited $$flag; done

alpha-scroll: private SOFTWARE_FIXTURES = --ro-bind "$(abspath $(XCOMPMGR))" /fixtures/xcompmgr $(if $(filter zen,$(SCROLL_APPS)),--ro-bind "$(ZEN_ROOT)" /opt/zen-browser-bin)
alpha-scroll: $(BINARY) build/test-scroll_live
	@test -x "$(XCOMPMGR)" || { echo "Set XCOMPMGR to the path of an xcompmgr executable"; exit 1; }
	@set -e; for app in $(SCROLL_APPS); do \
	    echo "Alpha preview browser $$app at $(PREVIEW_HZ) Hz"; $(SOFTWARE_SESSION) timeout 55 build/test-scroll_live "$$app" --preview "$(PREVIEW_HZ)" --alpha; done

framed-scroll: private SOFTWARE_FIXTURES = --ro-bind "$(abspath $(XCOMPMGR))" /fixtures/xcompmgr $(if $(filter zen,$(SCROLL_APPS)),--ro-bind "$(ZEN_ROOT)" /opt/zen-browser-bin)
framed-scroll: $(BINARY) build/test-scroll_live
	@test -x "$(XCOMPMGR)" || { echo "Set XCOMPMGR to the path of an xcompmgr executable"; exit 1; }
	@set -e; for app in $(SCROLL_APPS); do \
	    echo "Framed preview browser $$app at $(PREVIEW_HZ) Hz"; $(SOFTWARE_SESSION) timeout 55 build/test-scroll_live "$$app" --preview "$(PREVIEW_HZ)" --framed; done

build/test-latency_live: tests/app_display.fsc tests/clipboard_live.fsc
LATENCY_HZ ?= 60 144
.PHONY: latency composited-latency
latency: $(BINARY) build/test-latency_live
	@set -e; for hz in $(LATENCY_HZ); do \
	    echo "Latency refresh $$hz Hz"; \
	    $(SOFTWARE_SESSION) timeout 120 build/test-latency_live --refresh "$$hz"; \
	done
composited-latency: private SOFTWARE_FIXTURES = --ro-bind "$(abspath $(XCOMPMGR))" /fixtures/xcompmgr
composited-latency: $(BINARY) build/test-latency_live
	@test -x "$(XCOMPMGR)" || { echo "Set XCOMPMGR to the path of an xcompmgr executable"; exit 1; }
	@set -e; for hz in $(LATENCY_HZ); do \
	    echo "Composited latency refresh $$hz Hz"; \
	    $(SOFTWARE_SESSION) timeout 120 build/test-latency_live --refresh "$$hz" --composited; \
	done

.PHONY: raster raster-arcs perf editors gtk-editor qt-editor resize-sync multilingual
build/test-raster_live: tests/arc_compare.fsc
build/test-raster_live build/test-gtk_workflow_live build/test-qt_workflow_live: tests/app_display.fsc tests/clipboard_live.fsc
build/test-resize_sync_live: tests/app_display.fsc tests/clipboard_live.fsc tests/sync_live.fsc tests/wm_live.fsc
raster: $(BINARY) build/test-raster_live
	$(SOFTWARE_SESSION) timeout 45 build/test-raster_live

raster-arcs: $(BINARY) build/test-raster_live
	$(SOFTWARE_SESSION) timeout 90 build/test-raster_live --arcs

perf: $(BINARY) build/test-perf_live
	$(SOFTWARE_SESSION) timeout 75 build/test-perf_live

editors: gtk-editor qt-editor resize-sync multilingual
gtk-editor: $(BINARY) build/test-gtk_workflow_live
	$(SOFTWARE_SESSION) timeout 45 build/test-gtk_workflow_live

FEATHERPAD_ROOT ?=
qt-editor resize-sync multilingual: private SOFTWARE_FIXTURES = $(if $(FEATHERPAD_ROOT),--ro-bind "$(FEATHERPAD_ROOT)" /featherpad)
qt-editor: $(BINARY) build/test-qt_workflow_live
	$(SOFTWARE_SESSION) timeout 45 build/test-qt_workflow_live $(if $(FEATHERPAD_ROOT),/featherpad)
resize-sync: $(BINARY) build/test-resize_sync_live
	$(SOFTWARE_SESSION) timeout 60 build/test-resize_sync_live $(if $(FEATHERPAD_ROOT),/featherpad)

build/test-multilingual_live: tests/app_display.fsc tests/clipboard_live.fsc
multilingual: $(BINARY) build/test-multilingual_live
	$(SOFTWARE_SESSION) timeout 45 build/test-multilingual_live
	$(SOFTWARE_SESSION) timeout 45 build/test-multilingual_live --qt $(if $(FEATHERPAD_ROOT),/featherpad)

.PHONY: gpu
gpu: $(BINARY) build/test-live
	timeout 40 build/test-live --vulkan $(RENDER_ARG)

# Optional diskless KVM regression. VKMS_TOOLS may point at an extracted
# directory containing usr/bin, usr/lib and usr/share/qemu.
VKMS_TOOLS ?= $(if $(wildcard build/virtual-tools/usr/bin/qemu-system-x86_64),$(CURDIR)/build/virtual-tools)
VKMS_KERNEL ?= $(shell uname -r)
VKMS_MODULES = /usr/lib/modules/$(VKMS_KERNEL)
VKMS_VGEM ?= 0
VKMS_SUSPEND ?= 0
VKMS_GROUPS ?= 0
VKMS_SDL ?= 0
SDL_X11_LIBS = $(addprefix /usr/lib/,libSDL3.so.0 libXcursor.so.1 libXfixes.so.3 libXi.so.6 libXrandr.so.2 libXss.so.1 libXinerama.so.1)
VM_DIR = $(if $(filter virgl,$@),build/virgl,build/vm)
VM_SERVER ?= $(BINARY)
VM_CHECK ?= build/lopix-display-check
VM_MONO_FONT ?= $(shell fc-match -f '%{file}' monospace)
VKMS_ROOT = $(VM_DIR)/root
VKMS_BIN = $(VKMS_TOOLS)/usr/bin
VKMS_LIB = $(VKMS_TOOLS)/usr/lib
VKMS_QEMU = $(VKMS_BIN)/qemu-system-x86_64
VKMS_LIBS = /usr/lib/libkmod.so.2 /usr/lib/libinput.so.10 /usr/lib/libudev.so.1 $(VKMS_LIB)/libseat.so.1

# Both QEMU processes have a private /dev, network and /tmp. The test
# display sockets and the virtual render node stay inside the guest.
VM_USR = --ro-bind /usr /usr
VM_RUN = bwrap --unshare-all --die-with-parent --new-session --clearenv \
	$(VM_USR) --ro-bind /etc /etc --ro-bind "$(VKMS_TOOLS)/usr" /tools/usr \
	--symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib64 /lib64 \
	--dev /dev --dev-bind /dev/kvm /dev/kvm --proc /proc --tmpfs /tmp \
	--setenv LANG C.UTF-8 --setenv PATH /usr/bin:/bin --setenv HOME /tmp \
	--setenv QEMU_MODULE_DIR /tools/usr/lib/qemu --setenv LD_LIBRARY_PATH /tools/usr/lib \
	--ro-bind "$(VKMS_MODULES)/vmlinuz" /kernel --ro-bind "$(CURDIR)/$(VM_DIR)/initramfs" /initramfs \
	--chdir /tmp
VM_QEMU = /tools/usr/bin/qemu-system-x86_64 -L /tools/usr/share/qemu \
	-no-user-config -nodefaults -cpu host -accel kvm -no-reboot -serial stdio \
	-nic none -monitor none -kernel /kernel -initrd /initramfs -append "console=ttyS0 panic=-1 loglevel=4"

build/vm/init: tests/vkms/consoles.fsc tests/vkms/init.fsc tests/vkms/touch_devices.fsc tests/vkms/devices.fsc tests/vkms/crc.fsc tests/vkms/scroll.fsc tests/vkms/wheel_order.fsc tests/vkms/link.fsc tests/vkms/modeswitch.fsc tests/guest_devices.fsc tests/process_stats.fsc
build/virgl/init: tests/vkms/virgl.fsc tests/vkms/virtio.fsc tests/dri3_live.fsc src/gpu/gbm.fsc src/gpu/timeline.fsc tests/process_stats.fsc
build/test-soak: tests/process_stats.fsc
build/test-reset_soak: tests/process_stats.fsc
build/test-virgl_live: tests/glx_live.fsc tests/egl_live.fsc tests/vulkan_live.fsc
build/test-gpu_check: tests/card_pictures.fsc tests/picture_live.fsc tests/dri3_live.fsc tests/metrics_report.fsc tests/present_live.fsc
build/test-virtual_monitor build/test-native_game_live: tests/volley.fsc
build/lopix-display-check: tests/display_check.fsc tests/display_hardware.fsc tests/vkms/timing.fsc tests/present_live.fsc tests/dri3_live.fsc src/gpu/gbm.fsc src/gpu/timeline.fsc VERSION Makefile $(FLAGS_USED) | build
	$(COMPILE) --mem-warnings-as-errors $< -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

build/virgl/init build/vm/init: tests/vkms/boot.fsc tests/vkms/timing.fsc tests/vkms/color.fsc tests/present_live.fsc tests/vkms/display_probe.fsc tests/guest_devices.fsc Makefile $(FLAGS_USED) | build
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors $(if $(filter build/virgl/init,$@),tests/vkms/virgl.fsc,tests/vkms/init.fsc) -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

# VKMS_LEGACY=1 runs a display guest with the old KMS calls. Its log then has to
# say so, and otherwise that the server used atomic control.
VKMS_LEGACY ?= 0
VM_WAY = $(if $(filter 1,$(VKMS_LEGACY)),legacy,atomic)
VM_SUFFIX = $(if $(filter 1,$(VKMS_LEGACY)),-legacy)

define VM_BASE
	@test -e $(VKMS_MODULES)/vmlinuz && test -x $(VKMS_QEMU)
	rm -rf $(VKMS_ROOT)
	mkdir -p $(addprefix $(VKMS_ROOT)/,bin dev proc sys run tmp usr/lib usr/share)
	ln -s usr/lib $(VKMS_ROOT)/lib64
	ln -s usr/lib $(VKMS_ROOT)/lib
	cp $(VM_DIR)/init $(VKMS_ROOT)/init
	touch $(VKMS_ROOT)/lopix-vkms-initramfs
	$(if $(filter 1,$(VKMS_LEGACY)),touch $(VKMS_ROOT)/legacy-kms)
	cp "$(VM_SERVER)" $(VKMS_ROOT)/bin/lopix-server
	cp "$(VM_CHECK)" $(VKMS_ROOT)/bin/lopix-display-check
	mkdir -p $(VKMS_ROOT)/etc/fonts $(VKMS_ROOT)/usr/share/fonts
	cp -rL /etc/fonts/fonts.conf /etc/fonts/conf.d $(VKMS_ROOT)/etc/fonts/
	cp -L "$(VM_MONO_FONT)" $(VKMS_ROOT)/usr/share/fonts/
	cp $(VKMS_BIN)/busybox $(VKMS_BIN)/seatd $(VKMS_ROOT)/bin/
	cp -r /usr/share/libinput $(VKMS_ROOT)/usr/share/
	mkdir -p $(VKMS_ROOT)/usr/lib/udev/rules.d
	cp /usr/lib/udev/rules.d/60-input-id.rules $(VKMS_ROOT)/usr/lib/udev/rules.d/
	cp /usr/bin/udevadm $(VKMS_ROOT)/bin/systemd-udevd
	cp -L $(VKMS_LIBS) $(VKMS_ROOT)/usr/lib/
	ldd /usr/bin/udevadm "$(VM_SERVER)" "$(VM_CHECK)" $(VM_DIR)/init $(VKMS_BIN)/seatd $(VKMS_LIBS) $(VM_EXTRA_LIBS) | awk '$$2 == "=>" && $$3 ~ /^\// {print $$3}' | sort -u | xargs -r cp -L -t $(VKMS_ROOT)/usr/lib/
endef

.PHONY: vkms virgl
ifeq ($(VKMS_SDL),1)
vkms: private VM_EXTRA_LIBS = build/test-fullscreen_live $(SDL_X11_LIBS) /usr/bin/xrandr
vkms: build/test-fullscreen_live
endif
vkms: $(VM_SERVER) $(VM_CHECK) build/vm/init
	$(VM_BASE)
ifeq ($(VKMS_SDL),1)
	cp build/test-fullscreen_live $(VKMS_ROOT)/bin/test-fullscreen
	cp /usr/bin/xrandr $(VKMS_ROOT)/bin/
	cp -L $(SDL_X11_LIBS) $(VKMS_ROOT)/usr/lib/
endif
	cp -r /usr/share/libwacom $(VKMS_ROOT)/usr/share/
	zstd -dc $(VKMS_MODULES)/kernel/drivers/input/misc/uinput.ko.zst > $(VKMS_ROOT)/uinput.ko
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/vkms/vkms.ko.zst > $(VKMS_ROOT)/vkms.ko
ifeq ($(VKMS_VGEM),1)
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/vgem/vgem.ko.zst > $(VKMS_ROOT)/vgem.ko
endif
ifeq ($(VKMS_SUSPEND),1)
	touch $(VKMS_ROOT)/check-guest-suspend
endif
ifeq ($(VKMS_GROUPS),1)
	mkdir -p $(VKMS_ROOT)/usr/share/X11
	cp -L /usr/lib/libxkbcommon.so.0 $(VKMS_ROOT)/usr/lib/
	cp -rL /usr/share/X11/xkb $(VKMS_ROOT)/usr/share/X11/
	touch $(VKMS_ROOT)/check-guest-groups
endif
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	$(VM_RUN) -- timeout -k 2 35 $(VM_QEMU) -m 640M -display none \
	  > build/vm/console.log 2>&1 || { tail -n 40 build/vm/console.log; exit 1; }
	tail -n 20 build/vm/console.log
	grep -q '^LOPIX_VKMS_PASS' build/vm/console.log
	grep -q ' control $(VM_WAY)' build/vm/console.log
	grep -q '^Input passed for motion' build/vm/console.log
	grep -q '^Guest console keys passed' build/vm/console.log
	test "$$(grep -c '^Guest .* passed, events' build/vm/console.log)" -eq 4
	grep -q '^Rechecked the original viewport and scanout after input' build/vm/console.log
	grep -q '^Guest display check rejected incorrect render expectation' build/vm/console.log
	test "$$(grep -c '^Lopix display check passed' build/vm/console.log)" -eq 2
	grep -q '^Guest RandR native modes 1024x768 -> 800x600 -> 640x480' build/vm/console.log
	grep -q '^Guest RandR legacy restore 1024x768' build/vm/console.log
	grep -q '^Guest VKMS offset window and pointer reproduced the original checksum' build/vm/console.log
	grep -q '^Guest VKMS 99 switches' build/vm/console.log
ifeq ($(VKMS_SDL),1)
	grep -q '^Guest xrandr changed and restored VKMS' build/vm/console.log
	grep -q '^Guest SDL3 exclusive' build/vm/console.log
endif
	grep -q '^Guest RandR observed disconnect and reconnect' build/vm/console.log
	grep -q '^Guest RandR tracked unplug while away from VT' build/vm/console.log
ifeq ($(VKMS_GROUPS),1)
	grep -q '^Guest layout switching passed' build/vm/console.log
endif
ifeq ($(VKMS_SUSPEND),1)
	grep -q '^Guest suspend ms ' build/vm/console.log
endif

# Keep both host render nodes and desktop sockets out of the virtual GPU
# test. Optional Vulkan uses udmabuf for CPU memory. SDL runs on Xvfb.
VIRGL_RUN = $(VM_RUN) $(VENUS_HOST) --perms 1777 --dir /tmp/.X11-unix \
	--setenv SDL_VIDEODRIVER x11 --setenv SDL_AUDIODRIVER dummy \
	--setenv LIBGL_ALWAYS_SOFTWARE 1 --setenv GALLIUM_DRIVER llvmpipe \
	--ro-bind "$(CURDIR)/build/test-virtual_monitor" /monitor \
	-- xvfb-run -a -s '-screen 0 1600x1200x24 -nolisten tcp'
VIRGL_CLIENT = build/test-virgl_live
VIRGL_SWAPS ?= 40
VIRGL_TIMEOUT ?= 120
VIRGL_GAME ?= 0
VIRGL_APP ?= none
VIRGL_PROTON_SECONDS ?= 0
VIRGL_VULKAN ?= $(if $(filter proton,$(VIRGL_APP)),1,0)
VIRGL_APP_DMA ?= $(if $(filter proton,$(VIRGL_APP)),1,0)
ifneq ($(VIRGL_APP_DMA),0)
ifneq ($(VIRGL_APP_DMA),1)
$(error VIRGL_APP_DMA must be 0 or 1)
endif
ifeq ($(VIRGL_APP),none)
$(error VIRGL_APP_DMA=1 requires VIRGL_APP=chromium, firefox, zen, code or proton)
endif
endif
VIRGL_RAM = 1792M
VENUS_ROOT ?= $(if $(wildcard build/venus/usr/lib/libvulkan_virtio.so),$(CURDIR)/build/venus)
# The server finds these by itself when it draws with OpenGL ES.
GLES_LIBS = /usr/lib/libEGL.so.1 /usr/lib/libGLESv2.so.2
VIRGL_LIBS = /usr/lib/libGLX_mesa.so.0 /usr/lib/libEGL_mesa.so.0 /usr/lib/gbm/dri_gbm.so /usr/lib/dri/virtio_gpu_dri.so
ifeq ($(VIRGL_VULKAN),1)
ifneq ($(VKMS_TOOLS),)
# virglrenderer invokes its render server by its absolute installation path.
virgl: private VM_USR = --overlay-src /usr --overlay-src "$(VKMS_TOOLS)/usr" --ro-overlay /usr
endif
VENUS_HOST = --dev-bind /dev/udmabuf /dev/udmabuf --setenv VK_DRIVER_FILES /usr/share/vulkan/icd.d/lvp_icd.json
VENUS_MEMORY = -object memory-backend-memfd,id=mem,size=$(VIRGL_RAM),share=on -machine memory-backend=mem
VENUS_GPU = ,blob=on,hostmem=512M,venus=on
VENUS_LIBS = $(VENUS_ROOT)/usr/lib/libvulkan_virtio.so /usr/lib/libvulkan.so.1
VIRGL_LIBS += $(VENUS_LIBS) /usr/bin/vkcube /usr/bin/timeout
endif
ifeq ($(VIRGL_GAME),1)
VIRGL_GAME_LIBS = /usr/lib/libSDL2-2.0.so.0 $(SDL_X11_LIBS) $(BLOBBY_ROOT)/usr/lib/libphysfs.so.1
VIRGL_LIBS += $(VIRGL_GAME_LIBS) build/test-native_game_live build/test-fullscreen_live
virgl: build/test-native_game_live build/test-fullscreen_live
endif
ifneq ($(VIRGL_APP),none)
VIRGL_RAM = 4096M
VIRGL_APP_TEST = build/test-browser_live
VIRGL_APP_TOOLS = $(addprefix /usr/bin/,timeout unshare dbus-run-session dbus-daemon xdotool)
VIRGL_APP_LIBS = $(addprefix /usr/lib/,libgtk-3.so.0 libxkbcommon-x11.so.0 libsoftokn3.so libfreeblpriv3.so \
	libnssckbi.so libEGL.so.1 libGLESv2.so.2 libGL.so.1 libgbm.so.1 libXss.so.1 libXtst.so.6 libasound.so.2)
ifeq ($(VIRGL_APP),chromium)
VIRGL_APP_EXTRA = /usr/lib/chromium/chromium /usr/lib/chromium/libEGL.so /usr/lib/chromium/libGLESv2.so
else ifeq ($(VIRGL_APP),firefox)
VIRGL_APP_EXTRA = /usr/lib/firefox/firefox /usr/lib/firefox/libxul.so /usr/lib/firefox/libmozgtk.so /usr/lib/firefox/libmozavcodec.so
else ifeq ($(VIRGL_APP),zen)
# Zen loads a system libavcodec at runtime. Include one installed versioned
# SONAME when present; override VIRGL_ZEN_LIBAVCODEC or leave it empty to omit.
VIRGL_ZEN_LIBAVCODEC ?= $(lastword $(shell ls -1 /usr/lib/libavcodec.so.[0-9]* 2>/dev/null | grep -Ex '/usr/lib/libavcodec\.so\.[0-9]+' | sort -V))
VIRGL_APP_LIBS += $(wildcard $(VIRGL_ZEN_LIBAVCODEC))
VIRGL_APP_EXTRA = $(addprefix $(ZEN_ROOT)/,zen-bin libxul.so libmozgtk.so libmozavcodec.so)
else ifeq ($(VIRGL_APP),code)
VIRGL_RAM = 6144M
VIRGL_APP_TEST = build/test-electron_live
VIRGL_APP_TOOLS += /usr/bin/bash /usr/bin/rg /usr/bin/env
VIRGL_APP_LIBS += /usr/lib/libsecret-1.so.0 /usr/lib/libxkbfile.so.1
VIRGL_APP_EXTRA = /usr/lib/electron42/electron /usr/lib/electron42/libEGL.so /usr/lib/electron42/libGLESv2.so
else ifeq ($(VIRGL_APP),proton)
ifneq ($(VIRGL_VULKAN)$(VIRGL_APP_DMA),11)
$(error VIRGL_APP=proton requires Vulkan and DMA-BUF)
endif
VIRGL_RAM = 6144M
VIRGL_APP_TEST = build/test-proton_game_live
VM_PROTON = /usr/share/steam/compatibilitytools.d/proton-cachyos-native
VM_PYTHON = $(notdir $(realpath /usr/bin/python3))
VIRGL_APP_TOOLS += /usr/bin/bash /usr/bin/env /usr/bin/bsdtar /usr/bin/$(VM_PYTHON)
VIRGL_APP_LIBS += $(addprefix /usr/lib/,libXxf86vm.so.1 libgnutls.so.30 libXcursor.so.1 libXinerama.so.1 \
	libXrandr.so.2 libXcomposite.so.1 libunwind.so.8 libusb-1.0.so.0)
VIRGL_APP_EXTRA = $(addprefix $(PROTON_ROOT)$(VM_PROTON)/files/bin/,wine wineserver) \
	$(wildcard $(PROTON_ROOT)$(VM_PROTON)/files/lib/wine/x86_64-unix/*.so /usr/lib/$(VM_PYTHON)/lib-dynload/*.so)
virgl: check-proton-fixtures
.PHONY: check-proton-fixtures
check-proton-fixtures:
	@test -x "$(PROTON_ROOT)$(VM_PROTON)/proton" && test -f "$(BROGUE_ZIP)" && test -r "$(BROGUE_ZIP)" || \
	    { echo "Provide PROTON_ROOT and BROGUE_ZIP for the Windows game guest"; exit 1; }
	@printf '%s\n' "$(VIRGL_PROTON_SECONDS)" | grep -Eq '^[0-9]{1,4}$$' && test "$(VIRGL_PROTON_SECONDS)" -le 3600 || \
	    { echo "VIRGL_PROTON_SECONDS must be 0 to 3600"; exit 1; }
else
$(error VIRGL_APP must be none, chromium, firefox, zen, code or proton)
endif
VIRGL_LIBS += $(VIRGL_APP_TOOLS) $(VIRGL_APP_LIBS) $(VIRGL_APP_EXTRA) $(VIRGL_APP_TEST)
virgl: $(VIRGL_APP_TEST)
endif
virgl: private VM_EXTRA_LIBS = $(VIRGL_LIBS) $(VIRGL_CLIENT) build/test-gpu_check build/test-stream_cases $(GLES_LIBS)
virgl: $(VM_SERVER) $(VM_CHECK) build/virgl/init $(VIRGL_CLIENT) build/test-gpu_check build/test-stream_cases build/test-virtual_monitor
	$(VM_BASE)
	mkdir -p $(VKMS_ROOT)/usr/lib/dri $(VKMS_ROOT)/usr/lib/gbm $(VKMS_ROOT)/usr/share/glvnd/egl_vendor.d
	cp -L /usr/lib/gbm/dri_gbm.so $(VKMS_ROOT)/usr/lib/gbm/
	cp -L /usr/lib/dri/virtio_gpu_dri.so $(VKMS_ROOT)/usr/lib/dri/
	cp -L /usr/lib/libGLX_mesa.so.0 /usr/lib/libEGL_mesa.so.0 $(VKMS_ROOT)/usr/lib/
	cp /usr/share/glvnd/egl_vendor.d/50_mesa.json $(VKMS_ROOT)/usr/share/glvnd/egl_vendor.d/
	cp $(VIRGL_CLIENT) $(VKMS_ROOT)/bin/test-virgl
	cp build/test-gpu_check $(VKMS_ROOT)/bin/gpu-check
	cp build/test-stream_cases $(VKMS_ROOT)/bin/stream-cases
	cp -L $(GLES_LIBS) $(VKMS_ROOT)/usr/lib/
ifeq ($(VIRGL_VULKAN),1)
	mkdir -p $(VKMS_ROOT)/usr/share/vulkan/icd.d
	cp /usr/bin/timeout /usr/bin/vkcube $(VKMS_ROOT)/bin/
	cp -L $(VENUS_LIBS) $(VKMS_ROOT)/usr/lib/
	cp $(VENUS_ROOT)/usr/share/vulkan/icd.d/virtio_icd.json $(VKMS_ROOT)/usr/share/vulkan/icd.d/
endif
ifeq ($(VIRGL_GAME),1)
	mkdir -p $(VKMS_ROOT)/usr/bin
	cp build/test-native_game_live $(VKMS_ROOT)/bin/test-game
	cp build/test-fullscreen_live $(VKMS_ROOT)/bin/test-fullscreen
	cp $(BLOBBY_ROOT)/usr/bin/blobby $(VKMS_ROOT)/usr/bin/
	cp -r $(BLOBBY_ROOT)/usr/share/blobby $(VKMS_ROOT)/usr/share/
	cp -L $(VIRGL_GAME_LIBS) $(VKMS_ROOT)/usr/lib/
endif
ifneq ($(VIRGL_APP),none)
	mkdir -p $(addprefix $(VKMS_ROOT)/,home/lopix usr/bin usr/lib/locale usr/share/X11 usr/share/fonts usr/share/glib-2.0/schemas etc/fonts)
	chmod 1777 $(VKMS_ROOT)/tmp
	chmod 700 $(VKMS_ROOT)/home/lopix
	printf 'root:x:0:0:root:/root:/bin/false\nlopix:x:1000:1000:Lopix:/home/lopix:/bin/false\n' > $(VKMS_ROOT)/etc/passwd
	printf 'root:x:0:\nlopix:x:1000:\n' > $(VKMS_ROOT)/etc/group
	cp $(VIRGL_APP_TOOLS) $(VKMS_ROOT)/usr/bin/
	cp -L $(VIRGL_APP_LIBS) /usr/lib/libpci.so.3 $(VKMS_ROOT)/usr/lib/
	cp -rL /usr/lib/locale/C.utf8 $(VKMS_ROOT)/usr/lib/locale/
	cp /usr/share/fonts/TTF/DejaVu*.ttf $(VKMS_ROOT)/usr/share/fonts/
	mkdir -p $(VKMS_ROOT)/usr/share/hwdata
	cp /usr/share/hwdata/pci.ids $(VKMS_ROOT)/usr/share/hwdata/
	cp -rL /usr/share/X11/xkb /usr/share/X11/locale $(VKMS_ROOT)/usr/share/X11/
	cp /usr/share/glib-2.0/schemas/gschemas.compiled $(VKMS_ROOT)/usr/share/glib-2.0/schemas/
ifeq ($(VIRGL_APP),proton)
	mkdir -p "$(VKMS_ROOT)$(VM_PROTON)"
	cp -a "$(PROTON_ROOT)$(VM_PROTON)/." "$(VKMS_ROOT)$(VM_PROTON)/"
	install -m 444 "$(BROGUE_ZIP)" $(VKMS_ROOT)/brogue.zip
	printf '%s' "$(VIRGL_PROTON_SECONDS)" > $(VKMS_ROOT)/proton-seconds
	tar -C /usr/lib --exclude='*/site-packages' --exclude='*/__pycache__' -cf - $(VM_PYTHON) | tar -C $(VKMS_ROOT)/usr/lib -xf -
	ln -s $(VM_PYTHON) $(VKMS_ROOT)/usr/bin/python3
	ln -s python3 $(VKMS_ROOT)/usr/bin/python
	ln -s ../usr/bin/bash $(VKMS_ROOT)/bin/bash
	ln -s bash $(VKMS_ROOT)/bin/sh
	cp -a /usr/share/alsa $(VKMS_ROOT)/usr/share/
else ifeq ($(VIRGL_APP),zen)
	mkdir -p $(VKMS_ROOT)/opt
	cp -a "$(ZEN_ROOT)/." $(VKMS_ROOT)/opt/zen-browser-bin/
	ln -s /opt/zen-browser-bin/zen-bin $(VKMS_ROOT)/usr/bin/zen-browser
else
	cp -a /usr/lib/$(VIRGL_APP) $(VKMS_ROOT)/usr/lib/
ifeq ($(VIRGL_APP),code)
	cp -a /usr/lib/electron42 $(VKMS_ROOT)/usr/lib/
	cp -L /usr/bin/code $(VKMS_ROOT)/usr/bin/
	ln -s ../usr/bin/bash $(VKMS_ROOT)/bin/bash
	ln -s bash $(VKMS_ROOT)/bin/sh
else
	ln -s ../lib/$(VIRGL_APP)/$(VIRGL_APP) $(VKMS_ROOT)/usr/bin/$(VIRGL_APP)
endif
endif
	cp $(VIRGL_APP_TEST) $(VKMS_ROOT)/bin/test-app
	zstd -dc $(VKMS_MODULES)/kernel/drivers/input/misc/uinput.ko.zst > $(VKMS_ROOT)/uinput.ko
ifeq ($(VIRGL_APP_DMA),1)
	touch $(VKMS_ROOT)/check-guest-app-dma
endif
endif
	printf '%s' "$(VIRGL_SWAPS)" > $(VKMS_ROOT)/swap-count
	zstd -dc $(VKMS_MODULES)/kernel/drivers/virtio/virtio_dma_buf.ko.zst > $(VKMS_ROOT)/virtio_dma_buf.ko
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/virtio/virtio-gpu.ko.zst > $(VKMS_ROOT)/virtio-gpu.ko
ifeq ($(VIRGL_APP),proton)
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 | zstd -q -1 -T2 > ../initramfs
else
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
endif
	$(VIRGL_RUN) glxinfo -B > build/virgl/renderer.log
	grep 'OpenGL renderer string: llvmpipe' build/virgl/renderer.log
	$(VIRGL_RUN) /monitor $(VIRGL_GAME) $(VIRGL_APP) /usr/bin/timeout -k 2 $(VIRGL_TIMEOUT) $(VM_QEMU) -smp 2 -m $(VIRGL_RAM) \
	  $(VENUS_MEMORY) -display sdl,gl=on -device virtio-gpu-gl-pci,xres=1024,yres=768$(VENUS_GPU) \
	  > build/virgl/console.log 2>&1 || { tail -n 35 build/virgl/console.log; exit 1; }
	tail -n 24 build/virgl/console.log
	grep -q '^LOPIX_VIRGL_PASS' build/virgl/console.log
	grep -q '^LOPIX_VIRGL_GLES_PASS' build/virgl/console.log
	grep -q '^LOPIX_VIRGL_AWAY_PASS' build/virgl/console.log
	grep -q '^Lopix display check passed' build/virgl/console.log
	grep -q '^Guest display check rejected incorrect render expectation' build/virgl/console.log
	grep -q '^Virtual monitor verified chart bars' build/virgl/console.log
ifneq ($(VIRGL_APP),none)
	grep -q '^LOPIX_VIRGL_APP_PASS $(VIRGL_APP)' build/virgl/console.log
	grep -q '^Guest input via libinput passed' build/virgl/console.log
ifeq ($(VIRGL_APP),proton)
	grep -q '^Virtual monitor saw Brogue title and dungeon' build/virgl/console.log
	grep -q '^Virtual monitor saw Brogue inventory cycles [1-9]' build/virgl/console.log
	grep -q '^Guest Brogue DXVK D3D9 swapchain on Venus' build/virgl/console.log
	grep -q '^Guest Brogue inventory cycles ' build/virgl/console.log
	grep -q '^Guest game server samples ' build/virgl/console.log
else ifneq ($(VIRGL_APP),code)
	grep -q '^Virtual monitor saw navigation, scrolling both ways and keyboard history' build/virgl/console.log
endif
endif
ifeq ($(VIRGL_APP_DMA),1)
	grep -q '^LOPIX_VIRGL_APP_DMA_PASS' build/virgl/console.log
endif
ifeq ($(VIRGL_GAME),1)
	grep -q '^LOPIX_VIRGL_GAME_PASS' build/virgl/console.log
	grep -q '^LOPIX_VIRGL_FULLSCREEN_PASS' build/virgl/console.log
	grep -q '^Virtual monitor saw SDL3 frame 5 size 320x240' build/virgl/console.log
endif
ifeq ($(VIRGL_VULKAN),1)
	grep -q '^LOPIX_VENUS_PASS' build/virgl/console.log
	test "$$(grep -c 'Selected GPU .*Virtio-GPU Venus (llvmpipe' build/virgl/console.log)" -eq 2
endif

.PHONY: qualify-virtual qualify-virtual-apps
qualify-virtual:
	$(MAKE) vkms VKMS_VGEM=1 VKMS_SUSPEND=1 VKMS_GROUPS=1 VKMS_SDL=1
	$(MAKE) virgl VIRGL_GAME=1 VIRGL_VULKAN=1

# Serialize the guests. Each gets its own clean profile, VM and server.
VIRGL_APPS ?= chromium firefox code $(if $(wildcard $(ZEN_ROOT)/zen-bin),zen)
qualify-virtual-apps:
	@set -e; for app in $(VIRGL_APPS); do \
	  for dma in 0 1; do \
	    echo "Testing $$app VIRGL_APP_DMA=$$dma"; \
	    $(MAKE) virgl VIRGL_APP=$$app VIRGL_APP_DMA=$$dma; \
	    cp build/virgl/console.log "build/virgl/$$app-$$dma.log"; \
	  done; \
	done

build/test-toolkit_live build/test-browser_live build/test-scroll_live: tests/clipboard_live.fsc tests/app_display.fsc
build/test-browser_live build/test-electron_live build/test-scroll_live: tests/guest_display.fsc tests/guest_devices.fsc

build/test-xdnd_live: tests/app_display.fsc tests/clipboard_live.fsc
.PHONY: toolkits
toolkits: $(BINARY) build/test-toolkit_live build/test-xdnd_live
	timeout 40 build/test-toolkit_live
	timeout 40 build/test-xdnd_live

build/test-mixed_soak: tests/app_display.fsc tests/clipboard_live.fsc tests/guest_display.fsc tests/guest_devices.fsc tests/browser_app.fsc tests/process_stats.fsc
MIXED_SECONDS ?= 60
MIXED_BROWSER ?= chromium
.PHONY: mixed-soak
mixed-soak: private SOFTWARE_FIXTURES = $(if $(FEATHERPAD_ROOT),--ro-bind "$(FEATHERPAD_ROOT)" /featherpad)
mixed-soak: $(BINARY) build/test-mixed_soak
	@set -e; raw='$(MIXED_SECONDS)'; \
	  case "$$raw" in ''|*[!0-9]*) echo "MIXED_SECONDS must be 1 to 86400"; exit 1;; esac; \
	  secs=$$(printf '%s\n' "$$raw" | sed 's/^0*//'); \
	  if [ -z "$$secs" ]; then secs=0; fi; \
	  if [ $${#secs} -gt 5 ] || [ "$$secs" -lt 1 ] || [ "$$secs" -gt 86400 ]; then \
	    echo "MIXED_SECONDS must be 1 to 86400"; exit 1; \
	  fi; \
	  $(SOFTWARE_SESSION) timeout $$((secs + 120)) build/test-mixed_soak --seconds "$$secs" --browser "$(MIXED_BROWSER)" $(if $(FEATHERPAD_ROOT),/featherpad)

SOAK_SECONDS ?= 8
SOAK_CLIENTS ?= 4
RESET_CYCLES ?= 100
.PHONY: soak reset-soak qualify-software
soak: $(BINARY) build/test-soak
	$(SOFTWARE_SESSION) timeout $$(( $(SOAK_SECONDS) + 30 )) build/test-soak --seconds "$(SOAK_SECONDS)" --clients "$(SOAK_CLIENTS)"
reset-soak: $(BINARY) build/test-reset_soak
	$(SOFTWARE_SESSION) timeout $$(( $(RESET_CYCLES) / 2 + 30 )) build/test-reset_soak --cycles "$(RESET_CYCLES)"
	$(SOFTWARE_SESSION) timeout 30 build/test-reset_soak --no-reset-control

# Run timing-sensitive probes separately from the application launches.
qualify-software: test-software applications-software editors native-game raster-arcs display-check-cases
	$(MAKE) nested-scroll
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
BLOBBY_ROOT ?= $(if $(wildcard build/blobby/usr/bin/blobby),$(CURDIR)/build/blobby)
.PHONY: native-game proton-game proton-game-radv
build/test-native_game_live: tests/app_display.fsc tests/clipboard_live.fsc
native-game: $(BINARY) build/test-native_game_live
	timeout 45 build/test-native_game_live $(if $(BLOBBY_ROOT),"$(BLOBBY_ROOT)")

build/test-proton_game_live: tests/app_display.fsc tests/clipboard_live.fsc tests/guest_display.fsc tests/guest_devices.fsc
proton-game: $(BINARY) build/test-proton_game_live
	timeout 75 build/test-proton_game_live "$(BROGUE_ZIP)" $(if $(PROTON_ROOT),"$(PROTON_ROOT)")
proton-game-radv: $(BINARY) build/test-proton_game_live
	timeout 75 build/test-proton_game_live --radv "$(BROGUE_ZIP)" $(if $(PROTON_ROOT),"$(PROTON_ROOT)")

# Opt-in software CPU renderer proof through unmodified Proton. The whole
# server, game and prefix run in one all-private Bubblewrap with no host
# display, home, device, render node or network. Each driver gets a fresh
# namespace, server, home and prefix. Set PROTON_ROOT and BROGUE_ZIP to
# absolute paths; startup covers a cold prefix under pressure.
PROTON_RENDER_SECONDS ?= 30
PROTON_RENDER_STARTUP ?= 120
PROTON_RENDER_SESSION = bwrap --unshare-all --die-with-parent --new-session --clearenv \
	--overlay-src /usr --overlay-src "$(PROTON_ROOT)/usr" --ro-overlay /usr \
	--symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib64 /lib64 \
	--dir /etc --ro-bind /etc/fonts /etc/fonts --dev /dev --proc /proc \
	--tmpfs /tmp --perms 1777 --dir /tmp/.X11-unix --dir /home --tmpfs /home/lopix \
	--setenv PATH /usr/bin:/bin --setenv HOME /home/lopix --setenv USER lopix \
	--setenv LOGNAME lopix --setenv LANG C.UTF-8 --setenv LOPIX_PROTON_PRIVATE_RENDERER 1 \
	--tmpfs /work --dir /work/build \
	--ro-bind "$(CURDIR)/$(BINARY)" /work/$(BINARY) \
	--ro-bind "$(CURDIR)/build/test-proton_game_live" /work/build/test-proton_game_live \
	--ro-bind "$(abspath $(BROGUE_ZIP))" /game.zip --chdir /work --
.PHONY: check-proton-renderers proton-renderers
check-proton-renderers:
	@test -n "$(PROTON_ROOT)" && case "$(PROTON_ROOT)" in /*) true;; *) false;; esac && \
	    test -x "$(PROTON_ROOT)/usr/share/steam/compatibilitytools.d/proton-cachyos-native/proton" || \
	    { echo "Set PROTON_ROOT to the absolute extracted proton-cachyos-native package root"; exit 1; }
	@test -n "$(BROGUE_ZIP)" && case "$(BROGUE_ZIP)" in /*) true;; *) false;; esac && \
	    test -f "$(BROGUE_ZIP)" && test -r "$(BROGUE_ZIP)" || \
	    { echo "Set BROGUE_ZIP to the absolute readable BrogueCE-v1.16-windows-x86_64.zip path"; exit 1; }
	@printf '%s\n' "$(PROTON_RENDER_SECONDS)" | grep -Eq '^[0-9]{1,4}$$' && \
	    test "$(PROTON_RENDER_SECONDS)" -ge 1 && test "$(PROTON_RENDER_SECONDS)" -le 3600 || \
	    { echo "PROTON_RENDER_SECONDS must be 1 to 3600"; exit 1; }
	@printf '%s\n' "$(PROTON_RENDER_STARTUP)" | grep -Eq '^[0-9]{1,4}$$' && \
	    test "$(PROTON_RENDER_STARTUP)" -ge 30 && test "$(PROTON_RENDER_STARTUP)" -le 600 || \
	    { echo "PROTON_RENDER_STARTUP must be 30 to 600"; exit 1; }
proton-renderers: check-proton-renderers $(BINARY) build/test-proton_game_live
	@set -e; \
	echo "Proton renderer negative log controls"; \
	$(PROTON_RENDER_SESSION) /usr/bin/timeout -k 2 60 build/test-proton_game_live --private-renderer-negative; \
	for driver in direct3d direct3d11 direct3d12; do \
	    echo "Proton renderer $$driver"; \
	    $(PROTON_RENDER_SESSION) /usr/bin/timeout -k 2 $$(( $(PROTON_RENDER_STARTUP) + $(PROTON_RENDER_SECONDS) + 180 )) \
	        build/test-proton_game_live --private-renderer "$$driver" "$(PROTON_RENDER_SECONDS)" "$(PROTON_RENDER_STARTUP)"; \
	done

STEAM_LIB32 ?= /usr/lib32
.PHONY: steam-bootstrap
build/test-steam_bootstrap: tests/app_display.fsc tests/clipboard_live.fsc
steam-bootstrap: $(BINARY) build/test-steam_bootstrap
	timeout 30 build/test-steam_bootstrap "$(STEAM_LIB32)"

build/test-electron_live: tests/clipboard_live.fsc tests/app_display.fsc

.PHONY: electron
electron: $(BINARY) build/test-electron_live
	timeout 65 build/test-electron_live

build/test-layout_live build/test-groups_live: tests/xkb_live.fsc
build/test-layout_split_live: tests/xkb_live.fsc tests/app_display.fsc tests/clipboard_live.fsc
build/test-layout_catalogue: tests/xkb_live.fsc tests/app_display.fsc tests/clipboard_live.fsc
build/test-layout_actions: tests/xkb_live.fsc tests/app_display.fsc tests/clipboard_live.fsc
LAYOUT_ACTIONS_TIMEOUT ?= 45
.PHONY: layout-actions
layout-actions: $(BINARY) build/test-layout_actions
	@set +e; status=0; \
	for mode in --startup-jp --startup-neo --live; do \
	  echo "layout-actions $$mode"; \
	  $(SOFTWARE_SESSION) timeout $(LAYOUT_ACTIONS_TIMEOUT) build/test-layout_actions "$$mode"; \
	  rc=$$?; echo "layout-actions $$mode exit $$rc"; \
	  if test "$$rc" -ne 0; then status=$$rc; fi; \
	done; exit $$status
LAYOUT_CATALOGUE_MODE ?=
LAYOUT_CATALOGUE_FILTERS ?=
LAYOUT_CATALOGUE_ARGS ?=
LAYOUT_CATALOGUE_TIMEOUT ?= 300
LAYOUT_CATALOGUE_MODE_ARG = $(if $(LAYOUT_CATALOGUE_MODE),$(if $(filter raw default --raw --default,$(LAYOUT_CATALOGUE_MODE)),,$(if $(filter --%,$(LAYOUT_CATALOGUE_MODE)),$(LAYOUT_CATALOGUE_MODE),--$(LAYOUT_CATALOGUE_MODE))))
.PHONY: layout-catalogue
layout-catalogue: $(BINARY) build/test-layout_catalogue
	$(SOFTWARE_SESSION) timeout $$(( $(LAYOUT_CATALOGUE_TIMEOUT) + 30 )) build/test-layout_catalogue --timeout $(LAYOUT_CATALOGUE_TIMEOUT) $(LAYOUT_CATALOGUE_MODE_ARG) $(foreach spec,$(LAYOUT_CATALOGUE_FILTERS) $(LAYOUT_CATALOGUE_ARGS),"$(spec)")
build/test-refresh_live: tests/vkms/timing.fsc tests/present_live.fsc tests/app_display.fsc tests/clipboard_live.fsc

.PHONY: applications
applications: toolkits browsers electron wine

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

.PHONY: install install-display-check install-license
.PHONY: display-check-cases
display-check-cases: private SOFTWARE_FIXTURES = $(if $(INSTALLED_CHECK),--ro-bind "$(INSTALLED_CHECK)" /work/build/lopix-display-check)
display-check-cases: build/test-display_cases $(if $(INSTALLED_CHECK),,build/lopix-display-check)
	$(SOFTWARE_SESSION) timeout 15 xvfb-run -a -s '-screen 0 640x480x24 -nolisten tcp' build/test-display_cases

install-license:
	install -Dm644 -t "$(DESTDIR)$(PREFIX)/share/licenses/lopix-server" LICENSE NOTICE

install-display-check: build/lopix-display-check install-license
	install -Dm755 build/lopix-display-check "$(DESTDIR)$(BINDIR)/lopix-display-check"
	install -Dm644 docs/lopix-display-check.1 "$(DESTDIR)$(MANDIR)/man1/lopix-display-check.1"

install: $(BINARY) install-license
	install -Dm755 $(BINARY) "$(DESTDIR)$(BINDIR)/lopix-server"
	install -Dm644 docs/lopix-server.1 "$(DESTDIR)$(MANDIR)/man1/lopix-server.1"
	install -dm755 "$(DESTDIR)$(DOCDIR)"
	install -m644 docs/package.md "$(DESTDIR)$(DOCDIR)/README.md"

# Build both archives from one local commit, even with a dirty working tree.
ifneq ($(filter dist package verify-package verify-virtual-package,$(MAKECMDGOALS)),)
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
	 compiler="$(FICSHC)"; toolchain_root="$(FICSH_ROOT)"; \
	 case "$$compiler" in */*) ;; *) compiler=$$(command -v -- "$$compiler") ;; esac; \
	 compiler=$$(realpath -- "$$compiler"); toolchain_root=$$(realpath -- "$$toolchain_root"); \
	 test -x "$$compiler"; test -d "$$toolchain_root"; \
	 tar -xzf "build/$$name.tar.gz" -C "$$stage"; \
	 mkdir -p "$$stage/$$name/build"; \
	 ln -s "$$toolchain_root" "$$stage/$$name/build/toolchain"; \
	 $(MAKE) -C "$$stage/$$name" install install-display-check DESTDIR="$$stage/image" PREFIX=/usr \
	   FICSH_ROOT=build/toolchain FICSHC="$$compiler"; \
	 test "$$("$$stage/image/usr/bin/lopix-server" --version)" = "lopix-server $$(cat "$$stage/$$name/VERSION")"; \
	 test "$$("$$stage/image/usr/bin/lopix-display-check" --version)" = "lopix-display-check $$(cat "$$stage/$$name/VERSION")"; \
	 tar --sort=name --owner=0 --group=0 --numeric-owner --mtime="@$$SOURCE_DATE_EPOCH" \
	     -cf "$$stage/image.tar" -C "$$stage/image" usr; \
	 gzip -n -9 < "$$stage/image.tar" > "$$stage/image.tar.gz"; \
	 mv "$$stage/image.tar.gz" "build/$$name-$$platform.tar.gz"; \
	 sha256sum "build/$$name-$$platform.tar.gz"

# Compare two fresh builds of the same revision. Test clients come from the
# source archive, the server exclusively from the unpacked binary archive.
.PHONY: verify-package verify-virtual-package check-installed
verify-package: package
	@set -eu; name="$(SNAPSHOT)"; platform="linux-$$(uname -m)"; \
	 stage=$$(mktemp -d "$$PWD/build/verify.XXXXXXXX"); trap 'rm -rf "$$stage"' EXIT; \
	 compiler="$(FICSHC)"; toolchain_root="$(FICSH_ROOT)"; \
	 case "$$compiler" in */*) ;; *) compiler=$$(command -v -- "$$compiler") ;; esac; \
	 compiler=$$(realpath -- "$$compiler"); toolchain_root=$$(realpath -- "$$toolchain_root"); \
	 test -x "$$compiler"; test -d "$$toolchain_root"; \
	 sha256sum "build/$$name.tar.gz" "build/$$name-$$platform.tar.gz" > "$$stage/sums"; \
	 alias="$$stage/toolchain-alias"; ln -s "$$toolchain_root" "$$alias"; \
	 $(MAKE) -s package REVISION="$(REVISION)" SOURCE_DATE_EPOCH="$(SOURCE_DATE_EPOCH)" FICSH_ROOT="$$alias" FICSHC="$$compiler"; \
	 sha256sum -c "$$stage/sums"; \
	 tar -xzf "build/$$name.tar.gz" -C "$$stage"; \
	 tar -xzf "build/$$name-$$platform.tar.gz" -C "$$stage"; \
	 test -s "$$stage/usr/share/man/man1/lopix-server.1"; \
	 test -s "$$stage/usr/share/man/man1/lopix-display-check.1"; \
	 "$$stage/usr/bin/lopix-display-check" --help >/dev/null; \
	 test -s "$$stage/usr/share/doc/lopix-server/README.md"; \
	 $(MAKE) -C "$$stage/$$name" check-installed INSTALLED_SERVER="$$stage/usr/bin/lopix-server" \
	   FICSH_ROOT="$$toolchain_root" FICSHC="$$compiler"

# Exercise the packaged executable and its matching test sources, even
# when the working copy has moved on. Retain the console logs only.
VERIFY_PROTON ?= 0
verify-virtual-package: verify-package
	@set -eu; name="$(SNAPSHOT)"; platform="linux-$$(uname -m)"; \
	 stage=$$(mktemp -d "$$PWD/build/verify-vm.XXXXXXXX"); trap 'rm -rf "$$stage"' EXIT; \
	 tar -xzf "build/$$name.tar.gz" -C "$$stage"; \
	 tar -xzf "build/$$name-$$platform.tar.gz" -C "$$stage"; \
	 server="$$stage/usr/bin/lopix-server"; check="$$stage/usr/bin/lopix-display-check"; \
	 $(MAKE) -C "$$stage/$$name" display-check-cases INSTALLED_CHECK="$$check"; \
	 for probe in vkms virgl $(if $(filter 1,$(VERIFY_PROTON)),proton); do \
	   target=virgl; dir=virgl; app=chromium; \
	   if test "$$probe" = vkms; then target=vkms; dir=vm; fi; \
	   if test "$$probe" = proton; then app=proton; fi; \
	   image="$$stage/$$name/build/$$dir"; result=0; \
	   $(MAKE) -C "$$stage/$$name" "$$target" VM_SERVER="$$server" VM_CHECK="$$check" \
	     VKMS_TOOLS="$(abspath $(VKMS_TOOLS))" VENUS_ROOT="$(abspath $(VENUS_ROOT))" BLOBBY_ROOT="$(abspath $(BLOBBY_ROOT))" \
	     VKMS_VGEM=1 VKMS_SUSPEND=1 VKMS_GROUPS=1 VKMS_SDL=1 VIRGL_GAME=1 VIRGL_VULKAN=1 VIRGL_APP="$$app" VIRGL_APP_DMA=1 || result=$$?; \
	   if test -f "$$image/console.log"; then mv "$$image/console.log" "build/$$name-$$probe.log"; fi; \
	   test "$$result" = 0; cmp "$$server" "$$image/root/bin/lopix-server"; \
	   cmp "$$check" "$$image/root/bin/lopix-display-check"; \
	 done

check-installed: private SOFTWARE_FIXTURES = --ro-bind "$(INSTALLED_SERVER)" /work/$(BINARY)
check-installed: build/test-live build/test-wire_client build/test-layout_live build/test-layout_split_live build/test-groups_live build/test-refresh_live build/test-two_outputs_live build/test-nested_repeat build/test-nested_sdl build/test-allow_events_live build/test-replay_live build/test-xi_keys_live build/test-accessx_live build/test-xi_pointer_live build/test-xi_replay_live $(MODE_CLIENTS)
	@test -x "$(INSTALLED_SERVER)"
	$(SOFTWARE_SESSION) timeout 45 build/test-live
	$(SOFTWARE_SESSION) timeout 45 build/test-layout_live
	$(SOFTWARE_SESSION) timeout 45 build/test-groups_live
	@echo "build/test-layout_split_live"; $(SOFTWARE_SESSION) timeout 30 build/test-layout_split_live
	$(SOFTWARE_SESSION) timeout 10 build/test-refresh_live 59.94
	$(SOFTWARE_SESSION) timeout 10 build/test-refresh_live 144
	@echo "build/test-two_outputs_live"; $(SOFTWARE_SESSION) timeout 45 build/test-two_outputs_live
	@echo "build/test-nested_repeat"; $(SOFTWARE_SESSION) timeout 45 build/test-nested_repeat
	@echo "build/test-nested_sdl"; $(SOFTWARE_SESSION) timeout 45 build/test-nested_sdl
	@echo "build/test-allow_events_live"; $(SOFTWARE_SESSION) timeout 45 build/test-allow_events_live
	@echo "build/test-replay_live"; $(SOFTWARE_SESSION) timeout 45 build/test-replay_live
	@echo "build/test-xi_keys_live"; $(SOFTWARE_SESSION) timeout 45 build/test-xi_keys_live
	@echo "build/test-accessx_live"; $(SOFTWARE_SESSION) timeout 45 build/test-accessx_live
	@echo "build/test-xi_pointer_live"; $(SOFTWARE_SESSION) timeout 45 build/test-xi_pointer_live
	@echo "build/test-xi_replay_live"; $(SOFTWARE_SESSION) timeout 60 build/test-xi_replay_live
	@set -e; for binary in $(MODE_CLIENTS); do $(SOFTWARE_SESSION) timeout 35 "$$binary"; done

include tests/vkms/xhost.mk

include tests/vkms/live.mk
include tests/vkms/desktop.mk

# VKMS_POWER=1 checks DPMS on both virtual outputs in place of the layouts.
VKMS_POWER ?= 0
.PHONY: dual
dual: private VM_DIR = build/dual
dual: private VM_CHECK = /usr/bin/xrandr
ifneq ($(strip $(COMPOSITE)),)
dual: private VM_EXTRA_LIBS = "$(COMPOSITE)"
endif
dual: $(VM_SERVER) build/dual/init
	$(VM_BASE)
	mv $(VKMS_ROOT)/bin/lopix-display-check $(VKMS_ROOT)/bin/xrandr
ifneq ($(strip $(COMPOSITE)),)
	cp "$(COMPOSITE)" $(VKMS_ROOT)/bin/lopix-composite
endif
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/vkms/vkms.ko.zst > $(VKMS_ROOT)/vkms.ko
ifeq ($(VKMS_POWER),1)
	touch $(VKMS_ROOT)/check-power
endif
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	$(VM_RUN) -- timeout -k 2 55 $(VM_QEMU) -m 640M -display none > $(VM_DIR)/console.log 2>&1 || { tail -n 40 $(VM_DIR)/console.log; exit 1; }
	tail -n 35 $(VM_DIR)/console.log
	grep -q '^LOPIX_DUAL_PASS' $(VM_DIR)/console.log
	grep -q ' control $(VM_WAY)' $(VM_DIR)/console.log

build/dual/init: tests/vkms/dual.fsc tests/vkms/boot.fsc tests/vkms/timing.fsc tests/present_live.fsc tests/vkms/modeswitch.fsc tests/vkms/link.fsc tests/vkms/crc.fsc tests/vkms/color.fsc tests/process_stats.fsc Makefile $(FLAGS_USED)
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors $< -o $@

.PHONY: native-color
native-color: private VM_DIR = build/native-color
native-color: private VM_CHECK = /usr/bin/xrandr
native-color: $(VM_SERVER) build/native-color/init
	$(VM_BASE)
	zstd -dc $(VKMS_MODULES)/kernel/drivers/gpu/drm/vkms/vkms.ko.zst > $(VKMS_ROOT)/vkms.ko
	cd $(VKMS_ROOT) && find . -print0 | cpio --quiet -0oH newc --owner=0:0 > ../initramfs
	$(VM_RUN) -- timeout -k 2 30 $(VM_QEMU) -m 640M -display none > $(VM_DIR)/console.log 2>&1
	tail -n 35 $(VM_DIR)/console.log
	grep -q 'HDR10 requires compatible SDR state' $(VM_DIR)/console.log
	grep -q '^LOPIX_NATIVE_COLOR_PASS' $(VM_DIR)/console.log
	grep -q ' control $(VM_WAY)' $(VM_DIR)/console.log

build/native-color/init: tests/vkms/native_color.fsc $(wildcard tests/vkms/*.fsc) tests/present_live.fsc tests/dri3_live.fsc Makefile $(FLAGS_USED)
	mkdir -p $(@D)
	$(COMPILE) -I tests/vkms --mem-warnings-as-errors $< -o $@
