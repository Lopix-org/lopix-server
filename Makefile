# Override FICSHC and FICSH_ROOT for other installations.
FICSH_ROOT ?= $(HOME)/Desktop/FicshScript
FICSHC ?= $(if $(wildcard $(FICSH_ROOT)/build/ficshc),$(FICSH_ROOT)/build/ficshc,ficshc)
FLAGS ?= -O2 --memory=fast
COMPILE = $(FICSHC) -I src -I $(FICSH_ROOT) $(FLAGS)
SOURCES := $(wildcard src/*.fsc)
BINARY := build/lopix-server

.PHONY: all check clean
all: $(BINARY)

build:
	mkdir -p build

$(BINARY): $(SOURCES) Makefile | build
	$(COMPILE) src/main.fsc -o $@

check:
	$(COMPILE) --check --mem-warnings-as-errors src/main.fsc

clean:
	rm -rf build

UNIT_NAMES := draw prop_cases color_cases window_cases
UNIT_BINS := $(addprefix build/test-,$(UNIT_NAMES))

build/test-%: tests/%.fsc $(SOURCES) Makefile | build
	$(COMPILE) --mem-warnings-as-errors $< -o $@

.PHONY: test integration
test: check $(UNIT_BINS)
	@set -e; for binary in $(UNIT_BINS); do echo "$$binary"; "$$binary"; done

integration: $(BINARY) build/test-live
	timeout 30 build/test-live
