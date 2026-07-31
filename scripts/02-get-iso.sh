#!/usr/bin/env bash
# Stages a clean Windows 11 ARM64 ISO you already have for driver injection.
#
# Get one from Microsoft directly:
#   https://www.microsoft.com/en-us/software-download/windows11arm64
# (or build your own via uupdump.net, the Media Creation Tool, etc.)
#
# Usage: ./02-get-iso.sh /path/to/Win11_ARM64.iso
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh
require 7z

src_iso="${1:-}"
if [ -z "$src_iso" ] || [ ! -f "$src_iso" ]; then
  echo "Usage: $0 /path/to/clean-windows11-arm64.iso" >&2
  exit 1
fi

echo "Checking ISO contains sources/boot.wim and sources/install.wim..."
listing="$(7z l "$src_iso")"
for wim in sources/boot.wim sources/install.wim; do
  grep -qi "$wim" <<<"$listing" || {
    echo "Error: $wim not found in $src_iso — is this a Windows install ISO?" >&2
    exit 1
  }
done

if ! grep -qi "arm64\|aa64" <<<"$listing"; then
  echo "Warning: couldn't confirm this is an ARM64 ISO from its file listing." >&2
  echo "Continuing anyway — make sure it actually is ARM64 before installing." >&2
fi

mkdir -p "$OUTPUT_DIR"
dest="$OUTPUT_DIR/$(basename "$src_iso")"
if [ "$(realpath "$src_iso")" != "$(realpath -m "$dest")" ]; then
  cp "$src_iso" "$dest"
fi
set_clean_iso "$dest"

echo "Using $dest as the clean base ISO (original filename preserved)."
echo "Next: ./03-fetch-drivers.sh && ./04-extract-wims.sh"
