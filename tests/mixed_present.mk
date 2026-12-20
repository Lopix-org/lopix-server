# make -f Makefile -f tests/mixed_present.mk mixed-present
build/test-mixed_present_live: tests/present_live.fsc tests/vkms/timing.fsc
.PHONY: mixed-present
mixed-present: build/test-present_cases build/test-mixed_present_live
	$(SOFTWARE_SESSION) timeout 10 build/test-present_cases
	$(SOFTWARE_SESSION) env LOPIX_MIXED_TEST=1 timeout 10 build/test-mixed_present_live
