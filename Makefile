SHELL := /bin/bash
FETCH_PYTHON := $(if $(wildcard ../.tools/dev/venvs/remote-net/bin/python),../.tools/dev/venvs/remote-net/bin/python,python3)

.PHONY: rootfs fetch-artifacts repack-rootfs stage-image validate-stage prepare-sdcard-root fetch-socbak-base pack-sdcard-local clean check

ROOTFS_OUT := out/rootfs

rootfs:
	./scripts/build-rootfs.sh

fetch-artifacts:
	$(FETCH_PYTHON) ./scripts/fetch-device-artifacts.py

repack-rootfs:
	./scripts/repack-rootfs.sh

stage-image:
	./scripts/stage-image.sh

validate-stage:
	./scripts/validate-stage.sh

prepare-sdcard-root:
	./scripts/prepare-sdcard-root.sh

fetch-socbak-base:
	$(FETCH_PYTHON) ./scripts/fetch-socbak-base.py

pack-sdcard-local:
	./scripts/pack-sdcard-local.sh

check:
	test -f scripts/build-rootfs.sh
	test -f scripts/fetch-device-artifacts.py
	test -f scripts/repack-rootfs.sh
	test -f scripts/stage-image.sh
	test -f scripts/validate-stage.sh
	test -f scripts/prepare-sdcard-root.sh
	test -f scripts/fetch-socbak-base.py
	test -f scripts/pack-sdcard-local.sh
	test -f config/rootfs/packages.txt
	test -f config/rootfs/debian.sources
	test -f docs/debian13-build-plan.md

clean:
	rm -rf $(ROOTFS_OUT)
