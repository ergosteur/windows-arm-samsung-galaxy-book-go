#!/usr/bin/env bash
# Shared config/helpers for the scripts in this directory.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-$REPO_ROOT/build}"
DRIVERS_DIR="$BUILD_DIR/drivers"
WIM_WORK_DIR="$BUILD_DIR/wim-work"
OUTPUT_DIR="$BUILD_DIR/output"

DRIVER_ARCHIVE_ID="samsung-galaxy-book-go-snapdragon-7c-gen-2-np340xla-drivers"
DRIVER_ZIP_NAME="Samsung_Galaxy_Book_Go_Snapdragon7cGen2_NP340XLA_Drivers.zip"
DRIVER_ARCHIVE_URL="https://archive.org/download/${DRIVER_ARCHIVE_ID}/${DRIVER_ZIP_NAME}"

# The clean source ISO keeps its original filename (build number and all),
# so downstream scripts track its path via this state file instead of a
# hardcoded name.
CLEAN_ISO_STATE="$BUILD_DIR/.clean-iso-path"

set_clean_iso() {
  echo "$1" > "$CLEAN_ISO_STATE"
}

get_clean_iso() {
  [ -f "$CLEAN_ISO_STATE" ] || {
    echo "No clean ISO recorded yet — run ./02-get-iso.sh first." >&2
    exit 1
  }
  local path
  path="$(cat "$CLEAN_ISO_STATE")"
  [ -f "$path" ] || {
    echo "Recorded clean ISO no longer exists: $path" >&2
    echo "Run ./02-get-iso.sh again." >&2
    exit 1
  }
  echo "$path"
}

require() {
  for prog in "$@"; do
    command -v "$prog" >/dev/null 2>&1 || {
      echo "Missing required tool: $prog" >&2
      exit 1
    }
  done
}

mkdir -p "$BUILD_DIR"
