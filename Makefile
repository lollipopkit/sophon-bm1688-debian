SHELL := /bin/bash
FETCH_PYTHON := $(if $(wildcard ../.tools/dev/venvs/remote-net/bin/python),../.tools/dev/venvs/remote-net/bin/python,python3)

.PHONY: rootfs fetch-artifacts repack-rootfs stage-image clean check

ROOTFS_OUT := out/rootfs

rootfs:
	./scripts/build-rootfs.sh

fetch-artifacts:
	$(FETCH_PYTHON) ./scripts/fetch-device-artifacts.py

repack-rootfs:
	./scripts/repack-rootfs.sh

stage-image:
	./scripts/stage-image.sh

check:
	test -f scripts/build-rootfs.sh
	test -f scripts/fetch-device-artifacts.py
	test -f scripts/repack-rootfs.sh
	test -f scripts/stage-image.sh
	test -f config/rootfs/packages.txt
	test -f config/rootfs/debian.sources
	test -f docs/debian13-build-plan.md

clean:
	rm -rf $(ROOTFS_OUT)
