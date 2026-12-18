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

UNIT_NAMES := draw prop_cases color_cases window_cases input_cases shm_cases render_cases xi_cases regions_cases monitor_cases composite_cases sync_cases present_cases dri3_cases
UNIT_BINS := $(addprefix build/test-,$(UNIT_NAMES))

build/test-live: tests/xi_live.fsc tests/render_live.fsc tests/nested_live.fsc tests/composite_live.fsc tests/sync_live.fsc tests/present_live.fsc tests/vulkan_live.fsc

build/test-%: tests/%.fsc $(SOURCES) Makefile | build
	$(COMPILE) --mem-warnings-as-errors $< -o $@.tmp.$$$$ && mv -f $@.tmp.$$$$ $@

.PHONY: test integration
test: check $(UNIT_BINS)
	@set -e; for binary in $(UNIT_BINS); do echo "$$binary"; "$$binary"; done

integration: $(BINARY) build/test-live build/test-wire_client
	timeout 30 build/test-live

.PHONY: gpu
gpu: $(BINARY) build/test-live
	timeout 40 build/test-live --vulkan
