#!/usr/bin/env python3
import json
import os
import posixpath
import stat
import sys
from pathlib import Path

try:
    import paramiko
except ImportError as exc:
    raise SystemExit(
        "missing python module 'paramiko'; use .tools/dev/venvs/remote-net/bin/python "
        "or install paramiko into your environment"
    ) from exc


HOST = os.environ.get("BM1688_HOST", "192.168.31.162")
USER = os.environ.get("BM1688_USER", "linaro")
PASSWORD = os.environ.get("BM1688_PASSWORD", "")
PORT = int(os.environ.get("BM1688_PORT", "22"))
FETCH_ROOT_RO = os.environ.get("BM1688_FETCH_ROOT_RO", "").lower() in {"1", "true", "yes"}

ROOT_DIR = Path(__file__).resolve().parent.parent
DEST_DIR = ROOT_DIR / "vendor" / f"device-{HOST}"
BOOT_DIR = DEST_DIR / "boot"
META_DIR = DEST_DIR / "meta"
ROOTFS_DIR = DEST_DIR / "rootfs"

BOOT_FILES = [
    "/boot/boot.itb",
    "/boot/fip.bin",
    "/boot/boot.scr.emmc",
    "/boot/multi.its",
]

OPTIONAL_FILES = [
    "/media/root-rw/.rootfs_rw.tgz",
]

META_COMMANDS = {
    "uname.txt": "uname -a",
    "cmdline.txt": "cat /proc/cmdline",
    "os-release.txt": "cat /etc/os-release",
    "ip-link.txt": "ip -br link",
    "mount.txt": "mount",
    "df.txt": "df -hT",
}


def ensure_password() -> None:
    if not PASSWORD:
        raise SystemExit("BM1688_PASSWORD is required")


def connect() -> paramiko.SSHClient:
    client = paramiko.SSHClient()
    client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    client.connect(
        HOST,
        port=PORT,
        username=USER,
        password=PASSWORD,
        timeout=15,
        look_for_keys=False,
        allow_agent=False,
    )
    return client


def sudo_exec(
    client: paramiko.SSHClient, command: str, *, pty: bool = True
) -> tuple[int, bytes, bytes]:
    wrapped = f"sudo -S -p '' {command}"
    stdin, stdout, stderr = client.exec_command(wrapped, get_pty=pty)
    stdin.write(PASSWORD + "\n")
    stdin.flush()
    out = stdout.read()
    err = stderr.read()
    code = stdout.channel.recv_exit_status()
    return code, out, err


def write_bytes(path: Path, data: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)


def fetch_file(sftp: paramiko.SFTPClient, remote_path: str, local_path: Path, required: bool) -> None:
    try:
        attrs = sftp.stat(remote_path)
    except FileNotFoundError:
        if required:
            raise
        return
    if stat.S_ISDIR(attrs.st_mode):
        raise RuntimeError(f"expected file, got directory: {remote_path}")
    local_path.parent.mkdir(parents=True, exist_ok=True)
    sftp.get(remote_path, str(local_path))


def collect_meta(client: paramiko.SSHClient) -> None:
    META_DIR.mkdir(parents=True, exist_ok=True)
    for name, command in META_COMMANDS.items():
        stdin, stdout, stderr = client.exec_command(command)
        out = stdout.read()
        err = stderr.read()
        code = stdout.channel.recv_exit_status()
        payload = out
        if err:
            payload += b"\n[stderr]\n" + err
        payload += f"\n[exit_code]\n{code}\n".encode()
        write_bytes(META_DIR / name, payload)


def fetch_root_ro_snapshot(client: paramiko.SSHClient) -> None:
    ROOTFS_DIR.mkdir(parents=True, exist_ok=True)
    local_tar = ROOTFS_DIR / "root-ro.tar.gz"
    command = "tar -C /media/root-ro --xattrs --acls -czf - ."
    code, out, err = sudo_exec(client, command, pty=False)
    if code != 0:
        raise RuntimeError(f"failed to snapshot /media/root-ro: {err.decode(errors='replace')}")
    write_bytes(local_tar, out)


def write_manifest() -> None:
    manifest = {
        "host": HOST,
        "user": USER,
        "boot_files": [Path(p).name for p in BOOT_FILES],
        "optional_files": [Path(p).name.lstrip(".") for p in OPTIONAL_FILES],
        "meta_files": sorted(p.name for p in META_DIR.glob("*")),
    }
    write_bytes(DEST_DIR / "manifest.json", json.dumps(manifest, indent=2).encode())


def main() -> int:
    ensure_password()
    DEST_DIR.mkdir(parents=True, exist_ok=True)

    client = connect()
    sftp = client.open_sftp()
    try:
        collect_meta(client)

        for remote in BOOT_FILES:
            fetch_file(sftp, remote, BOOT_DIR / Path(remote).name, required=True)

        for remote in OPTIONAL_FILES:
            fetch_file(sftp, remote, ROOTFS_DIR / Path(remote).name.lstrip("."), required=False)

        if FETCH_ROOT_RO:
            fetch_root_ro_snapshot(client)
        write_manifest()
    finally:
        sftp.close()
        client.close()

    print(f"artifact fetch complete: {DEST_DIR}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
