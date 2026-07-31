#!/usr/bin/env bash
# Rebuilds a bootable ISO from the clean ISO's boot catalog, swapping in the
# DISM-injected boot.wim/install.wim. Uses xorriso's "-boot_image any replay"
# so the original El Torito/EFI boot images are preserved exactly — we only
# change the two file contents, not the boot setup.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh
require xorriso

clean_iso="$OUTPUT_DIR/windows11-arm64-clean.iso"
injected="$WIM_WORK_DIR/injected"
boot_wim="$injected/boot.wim"
install_wim="$injected/install.wim"
out_iso="$OUTPUT_DIR/windows11-arm64-samsung-galaxybookgo.iso"

for f in "$clean_iso" "$boot_wim" "$install_wim"; do
  [ -f "$f" ] || { echo "Missing: $f" >&2; exit 1; }
done

rm -f "$out_iso"
xorriso -indev "$clean_iso" -outdev "$out_iso" \
  -boot_image any replay \
  -rm_r /sources/boot.wim /sources/install.wim -- \
  -map "$boot_wim" /sources/boot.wim \
  -map "$install_wim" /sources/install.wim \
  -commit

echo "Final ISO ready: $out_iso"
echo "Write it to USB with Rufus (or 'dd'/Etcher on Linux) and install as normal."
