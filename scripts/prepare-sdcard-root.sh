#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ -n "${BM1688_REPACK_DIR:-}" ]]; then
  echo "BM1688_REPACK_DIR mode is not restored yet; use pack-sdcard-local for local socbak packaging" >&2
  exit 1
fi

if [[ -n "${BM1688_BASE_SDCARD_TGZ:-}" ]]; then
  echo "BM1688_BASE_SDCARD_TGZ mode is not restored yet; use pack-sdcard-local for local socbak packaging" >&2
  exit 1
fi

exec "${ROOT_DIR}/scripts/pack-sdcard-local.sh"
