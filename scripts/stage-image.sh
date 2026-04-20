#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PACKAGE_DIR="${ROOT_DIR}/out/package"
STAGE_DIR="${ROOT_DIR}/out/stage"
STAGE_BOOT_DIR="${STAGE_DIR}/boot"
STAGE_PACKAGE_DIR="${STAGE_DIR}/package"
STAGE_META_DIR="${STAGE_DIR}/meta"
VENDOR_ROOT="${ROOT_DIR}/vendor"
DEVICE_DIR="${BM1688_DEVICE_DIR:-}"

require_file() {
  local path="$1"
  [[ -f "${path}" ]] || {
    echo "missing required file: ${path}" >&2
    exit 1
  }
}

resolve_device_dir() {
  if [[ -n "${DEVICE_DIR}" ]]; then
    echo "${DEVICE_DIR}"
    return
  fi

  local matches=()
  while IFS= read -r line; do
    matches+=("${line}")
  done < <(find "${VENDOR_ROOT}" -mindepth 1 -maxdepth 1 -type d -name 'device-*' | sort)

  if [[ "${#matches[@]}" -eq 0 ]]; then
    echo "no device artifact directory found under ${VENDOR_ROOT}" >&2
    echo "run 'make fetch-artifacts' first or set BM1688_DEVICE_DIR" >&2
    exit 1
  fi

  if [[ "${#matches[@]}" -gt 1 ]]; then
    echo "multiple device directories found; set BM1688_DEVICE_DIR explicitly" >&2
    printf '%s\n' "${matches[@]}" >&2
    exit 1
  fi

  echo "${matches[0]}"
}

copy_with_mode() {
  local src="$1"
  local dst="$2"
  install -Dm0644 "${src}" "${dst}"
}

main() {
  local device_dir
  device_dir="$(resolve_device_dir)"

  require_file "${PACKAGE_DIR}/rootfs.tgz"
  require_file "${PACKAGE_DIR}/rootfs_rw.tgz"
  require_file "${device_dir}/boot/boot.itb"
  require_file "${device_dir}/boot/fip.bin"
  require_file "${device_dir}/boot/boot.scr.emmc"
  require_file "${device_dir}/boot/multi.its"
  require_file "${device_dir}/manifest.json"

  rm -rf "${STAGE_DIR}"
  mkdir -p "${STAGE_BOOT_DIR}" "${STAGE_PACKAGE_DIR}" "${STAGE_META_DIR}"

  copy_with_mode "${device_dir}/boot/boot.itb" "${STAGE_BOOT_DIR}/boot.itb"
  copy_with_mode "${device_dir}/boot/fip.bin" "${STAGE_BOOT_DIR}/fip.bin"
  copy_with_mode "${device_dir}/boot/boot.scr.emmc" "${STAGE_BOOT_DIR}/boot.scr.emmc"
  copy_with_mode "${device_dir}/boot/multi.its" "${STAGE_BOOT_DIR}/multi.its"

  copy_with_mode "${PACKAGE_DIR}/rootfs.tgz" "${STAGE_PACKAGE_DIR}/rootfs.tgz"
  copy_with_mode "${PACKAGE_DIR}/rootfs_rw.tgz" "${STAGE_PACKAGE_DIR}/rootfs_rw.tgz"

  copy_with_mode "${device_dir}/manifest.json" "${STAGE_META_DIR}/source-device-manifest.json"

  cat > "${STAGE_META_DIR}/source-build.json" <<EOF
{
  "generated_at_utc": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "device_dir": "$(basename "${device_dir}")",
  "boot_source": "fetched-device",
  "rootfs_source": "local-repack",
  "rootfs_rw_source": "local-repack"
}
EOF

  cat > "${STAGE_DIR}/manifest.json" <<EOF
{
  "layout": "bm1688-stage-v1",
  "boot_files": [
    "boot/boot.itb",
    "boot/fip.bin",
    "boot/boot.scr.emmc",
    "boot/multi.its"
  ],
  "package_files": [
    "package/rootfs.tgz",
    "package/rootfs_rw.tgz"
  ],
  "meta_files": [
    "meta/source-device-manifest.json",
    "meta/source-build.json"
  ]
}
EOF

  cat <<EOF
stage complete
device_dir: ${device_dir}
stage_dir: ${STAGE_DIR}
EOF
}

main "$@"
