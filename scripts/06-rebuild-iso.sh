#!/usr/bin/env bash
# Rebuilds a bootable ISO with the DISM-injected boot.wim/install.wim, using
# the same genisoimage invocation UUP dump's own converter uses for ARM64:
# a single El Torito boot entry pointing at efi/microsoft/boot/efisys.bin
# (ARM64 Windows is UEFI-only — no BIOS/CSM entry needed or used).
#
# This does a real rebuild from a staged copy of the ISO's contents, rather
# than patching the original ISO in place — patching in place (e.g. via
# xorriso's "-boot_image any replay", tried first) preserves the original
# on-disc byte layout, which is wrong here: it can't reclaim space when the
# injected WIMs are larger than the originals, so it ends up appending the
# new data while leaving the old data physically in the image, nearly
# doubling the file size for no reason.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh
require 7z wimlib-imagex diff

# Need a real genisoimage/mkisofs (cdrkit/cdrtools) with actual UDF support
# — NOT the "xorriso -as mkisofs" emulation some distros symlink genisoimage
# to (Fedora/Bazzite included), which silently lacks -udf entirely. Try
# likely real locations first, falling back to whatever's on PATH.
genisoimage_bin=""
for candidate in \
  /home/linuxbrew/.linuxbrew/bin/mkisofs \
  /home/linuxbrew/.linuxbrew/bin/genisoimage \
  "$(command -v genisoimage 2>/dev/null)" \
  "$(command -v mkisofs 2>/dev/null)"; do
  [ -n "$candidate" ] && [ -x "$candidate" ] || continue
  help_output="$("$candidate" -help 2>&1 || true)"
  if grep -qi '^\s*-udf\b' <<<"$help_output"; then
    genisoimage_bin="$candidate"
    break
  fi
done
if [ -z "$genisoimage_bin" ]; then
  echo "Need a genisoimage/mkisofs build with real -udf support (the xorriso" >&2
  echo "'mkisofs' emulation some distros ship doesn't have it). Try:" >&2
  echo "  brew install cdrtools" >&2
  exit 1
fi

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

# Override with a symlink to a directory on a drive with more free space
# if the default location is tight -- staging needs roughly the source
# ISO's size again. rm -rf on a symlink only removes the link itself (not
# its target's contents), so this is safe to point elsewhere.
staging="${STAGING_DIR:-$WIM_WORK_DIR/iso-staging}"
rm -rf "$staging"
mkdir -p "$staging"

echo "Extracting ISO contents to staging folder..."
7z x "$clean_iso" -o"$staging" -y >/dev/null

echo "Overwriting sources/boot.wim and sources/install.wim with the injected versions..."
cp -f "$boot_wim" "$staging/sources/boot.wim"
cp -f "$install_wim" "$staging/sources/install.wim"

efisys="$staging/efi/microsoft/boot/efisys.bin"
[ -f "$efisys" ] || { echo "Expected boot file missing from staged ISO: $efisys" >&2; exit 1; }

iso_label="$(tr '[:lower:]' '[:upper:]' <<<"${clean_base%.*}")"

rm -f "$out_iso"
find "$staging" -exec touch {} +
"$genisoimage_bin" -b "efi/microsoft/boot/efisys.bin" -no-emul-boot \
  -udf -iso-level 3 -hide "*" -V "$iso_label" -o "$out_iso" "$staging"

echo "Final ISO ready: $out_iso"
echo "Write it to USB with Rufus (or 'dd'/Etcher on Linux) and install as normal."
