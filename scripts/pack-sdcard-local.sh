#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STAGE_DIR="${ROOT_DIR}/out/stage"
WORK_DIR="${ROOT_DIR}/out/local-pack"
OUT_DIR="${ROOT_DIR}/out/sdcard-root"
SOCBAK_BASE_DIR="${BM1688_SOCBAK_BASE_DIR:-}"
SOCBAK_TOOLS_DIR="${ROOT_DIR}/vendor/official/socbak/socbak"
REPACK_SCRIPT="${ROOT_DIR}/vendor/official/bm1688_repack/tools/bm_make_package.sh"
ARM64_SYSROOT="${ROOT_DIR}/out/rootfs/chroot"

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "missing required command: $1" >&2
    exit 1
  }
}

require_file() {
  local path="$1"
  [[ -f "${path}" ]] || {
    echo "missing required file: ${path}" >&2
    exit 1
  }
}

resolve_socbak_base() {
  if [[ -n "${SOCBAK_BASE_DIR}" ]]; then
    echo "${SOCBAK_BASE_DIR}"
    return
  fi
  local matches=()
  while IFS= read -r line; do
    matches+=("${line}")
  done < <(find "${ROOT_DIR}/vendor/socbak-base" -mindepth 1 -maxdepth 1 -type d -name 'device-*' | sort)
  if [[ "${#matches[@]}" -ne 1 ]]; then
    echo "set BM1688_SOCBAK_BASE_DIR explicitly" >&2
    exit 1
  fi
  echo "${matches[0]}"
}

make_wrapper() {
  local name="$1"
  local binary="$2"
  local target="${WORK_DIR}/wrappers/${name}"
  cat > "${target}" <<EOF
#!/usr/bin/env bash
exec /usr/bin/qemu-aarch64-static -L "${ARM64_SYSROOT}" "${SOCBAK_TOOLS_DIR}/binTools/${binary}" "\$@"
EOF
  chmod +x "${target}"
}

make_host_wrapper() {
  local name="$1"
  local binary="$2"
  local target="${WORK_DIR}/wrappers/${name}"
  cat > "${target}" <<EOF
#!/usr/bin/env bash
exec "${binary}" "\$@"
EOF
  chmod +x "${target}"
}

main() {
  require_cmd qemu-aarch64-static
  require_cmd sudo
  require_cmd bash
  require_cmd pigz
  require_cmd mkimage
  require_cmd mkfs.ext4
  require_cmd e2fsck
  require_cmd resize2fs
  require_cmd fsck.fat
  require_file "${ARM64_SYSROOT}/lib/ld-linux-aarch64.so.1"

  local base_dir
  base_dir="$(resolve_socbak_base)"

  require_file "${STAGE_DIR}/package/rootfs.tgz"
  require_file "${STAGE_DIR}/package/rootfs_rw.tgz"
  require_file "${base_dir}/fip.bin"
  require_file "${base_dir}/partition32G.xml"
  require_file "${base_dir}/sparse-file-boot"
  require_file "${base_dir}/sparse-file-recovery"
  require_file "${REPACK_SCRIPT}"

  rm -rf "${WORK_DIR}" "${OUT_DIR}"
  mkdir -p "${WORK_DIR}/wrappers" "${WORK_DIR}/output"

  cp "${base_dir}/fip.bin" "${WORK_DIR}/output/fip.bin"
  cp "${base_dir}/partition32G.xml" "${WORK_DIR}/output/partition32G.xml"
  cp "${base_dir}/sparse-file-boot" "${WORK_DIR}/output/sparse-file-boot"
  cp "${base_dir}/sparse-file-recovery" "${WORK_DIR}/output/sparse-file-recovery"
  cp "${STAGE_DIR}/package/rootfs.tgz" "${WORK_DIR}/output/rootfs.tgz"
  cp "${STAGE_DIR}/package/rootfs_rw.tgz" "${WORK_DIR}/output/rootfs_rw.tgz"

  make_host_wrapper mkimage "$(command -v mkimage)"
  make_host_wrapper advmv "$(command -v mv)"
  make_host_wrapper advcp "$(command -v cp)"
  make_wrapper mk_gpt mk_gpt
  make_host_wrapper mkfs.ext4 "$(command -v mkfs.ext4)"
  make_host_wrapper e2fsck "$(command -v e2fsck)"
  make_host_wrapper resize2fs "$(command -v resize2fs)"
  make_host_wrapper fsck.fat "$(command -v fsck.fat)"
  cp "${WORK_DIR}/wrappers/mk_gpt" "${WORK_DIR}/output/mk_gpt"
  chmod +x "${WORK_DIR}/output/mk_gpt"

  {
    echo '#!/usr/bin/env bash'
    echo 'set -e'
    echo 'cd "$(dirname "$0")/output"'
    tail -n +2 "${REPACK_SCRIPT}"
  } > "${WORK_DIR}/run-pack.sh"
  chmod +x "${WORK_DIR}/run-pack.sh"

  sudo env PATH="${WORK_DIR}/wrappers:/usr/bin:/bin:/usr/sbin:/sbin" \
    "${WORK_DIR}/run-pack.sh" \
    sdcard \
    "${WORK_DIR}/output/partition32G.xml" \
    "${WORK_DIR}/output"

  mkdir -p "${OUT_DIR}"
  cp -a "${WORK_DIR}/output/sdcard/." "${OUT_DIR}/"
  cat > "${OUT_DIR}/clawbox-sdcard-manifest.json" <<EOF
{
  "mode": "local-socbak-pack",
  "base_dir": "$(basename "${base_dir}")"
}
EOF

  echo "local sdcard pack complete"
  echo "output_dir: ${OUT_DIR}"
}

main "$@"
