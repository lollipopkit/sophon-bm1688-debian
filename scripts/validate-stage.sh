#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STAGE_DIR="${ROOT_DIR}/out/stage"

require_file() {
  local path="$1"
  [[ -f "${path}" ]] || {
    echo "missing required file: ${path}" >&2
    exit 1
  }
}

main() {
  require_file "${STAGE_DIR}/manifest.json"
  require_file "${STAGE_DIR}/boot/boot.itb"
  require_file "${STAGE_DIR}/boot/fip.bin"
  require_file "${STAGE_DIR}/boot/boot.scr.emmc"
  require_file "${STAGE_DIR}/boot/multi.its"
  require_file "${STAGE_DIR}/package/rootfs.tgz"
  require_file "${STAGE_DIR}/package/rootfs_rw.tgz"
  require_file "${STAGE_DIR}/meta/source-device-manifest.json"
  require_file "${STAGE_DIR}/meta/source-build.json"
  echo "stage validation passed: ${STAGE_DIR}"
}

main "$@"
