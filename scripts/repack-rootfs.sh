#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROOTFS_DIR="${ROOT_DIR}/out/rootfs/chroot"
ROOTFS_TARBALL="${ROOT_DIR}/out/rootfs/debian-13-arm64-rootfs.tar.zst"
PACKAGE_DIR="${ROOT_DIR}/out/package"
ROOTFS_TGZ="${PACKAGE_DIR}/rootfs.tgz"
ROOTFS_RW_TGZ="${PACKAGE_DIR}/rootfs_rw.tgz"

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "missing required command: $1" >&2
    exit 1
  }
}

main() {
  require_cmd tar
  mkdir -p "${PACKAGE_DIR}"

  if [[ ! -d "${ROOTFS_DIR}" ]]; then
    echo "missing rootfs directory: ${ROOTFS_DIR}" >&2
    echo "run 'make rootfs' first" >&2
    exit 1
  fi

  if [[ ! -f "${ROOTFS_TARBALL}" ]]; then
    echo "warning: rootfs tarball not found, continuing from directory tree" >&2
  fi

  tar -C "${ROOTFS_DIR}" -czpf "${ROOTFS_TGZ}" .

  local scratch
  scratch="$(mktemp -d)"
  mkdir -p "${scratch}/overlay"
  tar -C "${scratch}" -czpf "${ROOTFS_RW_TGZ}" .
  rm -rf "${scratch}"

  cat <<EOF
repack complete
rootfs.tgz: ${ROOTFS_TGZ}
rootfs_rw.tgz: ${ROOTFS_RW_TGZ}
EOF
}

main "$@"
