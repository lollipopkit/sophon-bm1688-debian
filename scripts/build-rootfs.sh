#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${ROOT_DIR}/out/rootfs"
CHROOT_DIR="${OUT_DIR}/chroot"
TARBALL="${OUT_DIR}/debian-13-arm64-rootfs.tar.zst"
PACKAGES_FILE="${ROOT_DIR}/config/rootfs/packages.txt"
SOURCES_FILE="${ROOT_DIR}/config/rootfs/debian.sources"
MOTD_FILE="${ROOT_DIR}/config/rootfs/motd"
DEFAULT_USER="${BM1688_DEFAULT_USER:-linaro}"
DEFAULT_PASSWORD="${BM1688_DEFAULT_PASSWORD:-}"

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "missing required command: $1" >&2
    exit 1
  }
}

mount_runtime_dirs() {
  install -d -m 0755 "${CHROOT_DIR}/dev"
  install -d -m 0755 "${CHROOT_DIR}/dev/pts"
  install -d -m 1777 "${CHROOT_DIR}/dev/shm"
  install -d -m 0555 "${CHROOT_DIR}/proc"
  install -d -m 0555 "${CHROOT_DIR}/sys"
  install -d -m 0755 "${CHROOT_DIR}/run"

  mountpoint -q "${CHROOT_DIR}/dev" || mount --bind /dev "${CHROOT_DIR}/dev"
  mountpoint -q "${CHROOT_DIR}/dev/pts" || mount --bind /dev/pts "${CHROOT_DIR}/dev/pts"
  mountpoint -q "${CHROOT_DIR}/dev/shm" || mount --bind /dev/shm "${CHROOT_DIR}/dev/shm"
  mountpoint -q "${CHROOT_DIR}/proc" || mount -t proc proc "${CHROOT_DIR}/proc"
  mountpoint -q "${CHROOT_DIR}/sys" || mount -t sysfs sysfs "${CHROOT_DIR}/sys"
  mountpoint -q "${CHROOT_DIR}/run" || mount --bind /run "${CHROOT_DIR}/run"
}

unmount_runtime_dirs() {
  local target
  for target in \
    "${CHROOT_DIR}/dev/pts" \
    "${CHROOT_DIR}/dev/shm" \
    "${CHROOT_DIR}/dev" \
    "${CHROOT_DIR}/proc" \
    "${CHROOT_DIR}/run" \
    "${CHROOT_DIR}/sys"; do
    if command -v mountpoint >/dev/null 2>&1 && mountpoint -q "${target}"; then
      umount "${target}" 2>/dev/null || umount -l "${target}" 2>/dev/null || true
    fi
  done
}

cleanup_runtime_dirs() {
  unmount_runtime_dirs

  rm -rf \
    "${CHROOT_DIR}/dev" \
    "${CHROOT_DIR}/proc" \
    "${CHROOT_DIR}/run" \
    "${CHROOT_DIR}/sys" \
    "${CHROOT_DIR}/tmp"

  install -d -m 0755 "${CHROOT_DIR}/dev"
  install -d -m 0555 "${CHROOT_DIR}/proc"
  install -d -m 0755 "${CHROOT_DIR}/run"
  install -d -m 0555 "${CHROOT_DIR}/sys"
  install -d -m 1777 "${CHROOT_DIR}/tmp"
}

require_root() {
  if [[ "${EUID}" -ne 0 ]]; then
    echo "this script must run as root" >&2
    echo "hint: sudo ./scripts/build-rootfs.sh" >&2
    exit 1
  fi
}

read_packages() {
  tr '\n' ',' < "${PACKAGES_FILE}" | sed 's/,$//'
}

main() {
  require_root
  require_cmd mmdebstrap
  require_cmd mountpoint
  require_cmd tar
  require_cmd zstd

  mkdir -p "${OUT_DIR}"
  rm -rf "${CHROOT_DIR}"

  local packages
  packages="$(read_packages)"

  mmdebstrap \
    --architectures=arm64 \
    --variant=minbase \
    --include="${packages}" \
    --components="main,contrib,non-free-firmware" \
    --format=directory \
    trixie \
    "${CHROOT_DIR}" \
    "$(awk '/^URIs:/ {print $2; exit}' "${SOURCES_FILE}")"

  install -Dm0644 "${SOURCES_FILE}" "${CHROOT_DIR}/etc/apt/sources.list.d/debian.sources"
  install -Dm0644 "${MOTD_FILE}" "${CHROOT_DIR}/etc/motd"

  cat > "${CHROOT_DIR}/etc/hostname" <<'EOF'
bm1688
EOF

  cat > "${CHROOT_DIR}/etc/hosts" <<'EOF'
127.0.0.1 localhost
127.0.1.1 bm1688
EOF

  mkdir -p "${CHROOT_DIR}/etc/systemd/network"
  cat > "${CHROOT_DIR}/etc/systemd/network/20-eth0-dhcp.network" <<'EOF'
[Match]
Name=eth0

[Network]
DHCP=yes
IPv6AcceptRA=yes
EOF

  mkdir -p "${CHROOT_DIR}/etc/netplan"
  cat > "${CHROOT_DIR}/etc/netplan/01-eth0-dhcp.yaml" <<'EOF'
network:
  version: 2
  renderer: networkd
  ethernets:
    eth0:
      dhcp4: true
      optional: true
EOF

  mkdir -p "${CHROOT_DIR}/etc/ssh/sshd_config.d"
  cat > "${CHROOT_DIR}/etc/ssh/sshd_config.d/10-bm1688-hardening.conf" <<'EOF'
PasswordAuthentication no
PermitRootLogin no
X11Forwarding no
PermitEmptyPasswords no
EOF

  mount_runtime_dirs

  env DEFAULT_USER="${DEFAULT_USER}" chroot "${CHROOT_DIR}" /bin/bash -lc '
    set -euo pipefail
    ln -sf /usr/share/zoneinfo/Etc/UTC /etc/localtime
    echo "en_US.UTF-8 UTF-8" > /etc/locale.gen
    locale-gen
    systemctl enable systemd-networkd systemd-resolved ssh
    systemctl mask serial-getty@tty1.service || true
    useradd -m -s /bin/bash "$DEFAULT_USER"
    usermod -aG sudo "$DEFAULT_USER"
    passwd -l root
    apt clean
  '

  if [[ -n "${DEFAULT_PASSWORD}" ]]; then
    env DEFAULT_USER="${DEFAULT_USER}" DEFAULT_PASSWORD="${DEFAULT_PASSWORD}" chroot "${CHROOT_DIR}" /bin/bash -lc '
      set -euo pipefail
      echo "$DEFAULT_USER:$DEFAULT_PASSWORD" | chpasswd
      sed -i "s/^PasswordAuthentication no$/PasswordAuthentication yes/" /etc/ssh/sshd_config.d/10-bm1688-hardening.conf
    '
  else
    env DEFAULT_USER="${DEFAULT_USER}" chroot "${CHROOT_DIR}" /bin/bash -lc '
      set -euo pipefail
      passwd -l "$DEFAULT_USER"
    '
  fi

  cleanup_runtime_dirs

  tar --zstd -C "${CHROOT_DIR}" -cpf "${TARBALL}" .

  cat <<EOF
rootfs build complete
chroot: ${CHROOT_DIR}
tarball: ${TARBALL}
EOF
}

main "$@"
