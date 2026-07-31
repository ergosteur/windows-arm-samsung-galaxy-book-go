#!/usr/bin/env bash
# Extracts boot.wim and install.wim from the clean ISO, and stages them
# together with the driver pack into build/wim-work/handoff/ — copy that
# whole folder to your Windows machine/VM for the DISM step
# (scripts/05-inject-drivers.ps1).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh
require 7z wimlib-imagex

iso="$OUTPUT_DIR/windows11-arm64-clean.iso"
[ -f "$iso" ] || { echo "Run ./02a-build-iso-uupdump.sh or ./02b-use-existing-iso.sh first (no ISO at $iso)." >&2; exit 1; }

driver_root="$(find "$DRIVERS_DIR/extracted" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | head -1)"
[ -n "$driver_root" ] || { echo "Run ./03-fetch-drivers.sh first (no extracted drivers found)." >&2; exit 1; }

handoff="$WIM_WORK_DIR/handoff"
rm -rf "$handoff"
mkdir -p "$handoff"

echo "Extracting sources/boot.wim and sources/install.wim from ISO..."
7z e "$iso" -o"$handoff" sources/boot.wim sources/install.wim -r -y >/dev/null

echo ""
echo "Editions found in install.wim (these are exactly what will carry through"
echo "to the final ISO — nothing here is added, dropped, or renamed):"
wimlib-imagex info "$handoff/install.wim" | grep -E "^Index|^Name" | paste - -
wimlib-imagex info "$handoff/install.wim" | grep -E "^Index|^Name" | paste - - \
  > "$WIM_WORK_DIR/source-editions.txt"

echo ""
echo "Copying driver pack..."
cp -r "$driver_root" "$handoff/drivers"

echo "Copying scripts/05-inject-drivers.ps1..."
cp "$(dirname "${BASH_SOURCE[0]}")/05-inject-drivers.ps1" "$handoff/"

cat <<EOF

Handoff folder ready: $handoff

Copy this whole folder to your Windows machine/VM, then in an elevated
PowerShell prompt from inside that folder run:

  Set-ExecutionPolicy -Scope Process Bypass
  .\\05-inject-drivers.ps1

When it finishes, copy the modified boot.wim and install.wim back to this
machine, into: $WIM_WORK_DIR/injected/
Then run: ./06-rebuild-iso.sh
EOF
