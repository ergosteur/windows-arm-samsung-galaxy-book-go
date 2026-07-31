#!/usr/bin/env bash
# Shared config/helpers for the scripts in this directory.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-$REPO_ROOT/build}"
UUP_DIR="$BUILD_DIR/uup"
DRIVERS_DIR="$BUILD_DIR/drivers"
WIM_WORK_DIR="$BUILD_DIR/wim-work"
OUTPUT_DIR="$BUILD_DIR/output"

DRIVER_ARCHIVE_ID="samsung-galaxy-book-go-snapdragon-7c-gen-2-np340xla-drivers"
DRIVER_ZIP_NAME="Samsung_Galaxy_Book_Go_Snapdragon7cGen2_NP340XLA_Drivers.zip"
DRIVER_ARCHIVE_URL="https://archive.org/download/${DRIVER_ARCHIVE_ID}/${DRIVER_ZIP_NAME}"

require() {
  for prog in "$@"; do
    command -v "$prog" >/dev/null 2>&1 || {
      echo "Missing required tool: $prog" >&2
      exit 1
    }
  done
}

mkdir -p "$BUILD_DIR"
