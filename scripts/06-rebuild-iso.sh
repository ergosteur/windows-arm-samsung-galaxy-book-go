#!/usr/bin/env bash
# Rebuilds a bootable ISO from the clean ISO's boot catalog, swapping in the
# DISM-injected boot.wim/install.wim. Uses xorriso's "-boot_image any replay"
# so the original El Torito/EFI boot images are preserved exactly — we only
# change the two file contents, not the boot setup.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh
require xorriso wimlib-imagex diff

clean_iso="$(get_clean_iso)"
injected="$WIM_WORK_DIR/injected"
boot_wim="$injected/boot.wim"
install_wim="$injected/install.wim"

# Keep the source ISO's name (build number and all), just tag it.
clean_base="$(basename "$clean_iso")"
out_iso="$OUTPUT_DIR/${clean_base%.*}_samsung-galaxybookgo.${clean_base##*.}"

for f in "$clean_iso" "$boot_wim" "$install_wim"; do
  [ -f "$f" ] || { echo "Missing: $f" >&2; exit 1; }
done

echo "Verifying editions in the injected install.wim match the original..."
source_editions="$WIM_WORK_DIR/source-editions.txt"
injected_editions="$(wimlib-imagex info "$install_wim" | grep -E "^Index|^Name" | paste - -)"
if [ -f "$source_editions" ]; then
  if ! diff -u "$source_editions" <(echo "$injected_editions") >/tmp/edition-diff.$$ 2>&1; then
    echo "WARNING: editions in the injected install.wim differ from the original ISO:" >&2
    cat /tmp/edition-diff.$$ >&2
    rm -f /tmp/edition-diff.$$
    read -rp "Continue anyway? [y/N] " ans
    [[ "$ans" =~ ^[Yy]$ ]] || exit 1
  else
    echo "OK — editions match:"
    echo "$injected_editions"
  fi
  rm -f /tmp/edition-diff.$$
else
  echo "(no source-editions.txt from 04-extract-wims.sh to compare against — skipping check)"
  echo "$injected_editions"
fi

rm -f "$out_iso"
xorriso -indev "$clean_iso" -outdev "$out_iso" \
  -boot_image any replay \
  -rm_r /sources/boot.wim /sources/install.wim -- \
  -map "$boot_wim" /sources/boot.wim \
  -map "$install_wim" /sources/install.wim \
  -commit

echo "Final ISO ready: $out_iso"
echo "Write it to USB with Rufus (or 'dd'/Etcher on Linux) and install as normal."
