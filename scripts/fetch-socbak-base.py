#!/usr/bin/env python3
import os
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
REMOTE_OUTPUT = os.environ.get("BM1688_SOCBAK_OUTPUT", "/socrepack/socbak/output")

ROOT_DIR = Path(__file__).resolve().parent.parent
DEST_DIR = ROOT_DIR / "vendor" / "socbak-base" / f"device-{HOST}"

REQUIRED_FILES = [
    "fip.bin",
    "partition32G.xml",
    "sparse-file-boot",
    "sparse-file-recovery",
]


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


def fetch_file(sftp: paramiko.SFTPClient, remote_path: str, local_path: Path) -> None:
    attrs = sftp.stat(remote_path)
    if stat.S_ISDIR(attrs.st_mode):
        raise RuntimeError(f"expected file, got directory: {remote_path}")
    local_path.parent.mkdir(parents=True, exist_ok=True)
    sftp.get(remote_path, str(local_path))


def main() -> int:
    ensure_password()
    client = connect()
    sftp = client.open_sftp()
    try:
      DEST_DIR.mkdir(parents=True, exist_ok=True)
      for name in REQUIRED_FILES:
        fetch_file(sftp, f"{REMOTE_OUTPUT}/{name}", DEST_DIR / name)
    finally:
      sftp.close()
      client.close()

    print(f"socbak base fetch complete: {DEST_DIR}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
