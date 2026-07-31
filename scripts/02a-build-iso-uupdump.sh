#!/usr/bin/env bash
# Runs the UUP dump Linux converter: downloads the real Windows Update files
# via aria2c and assembles a clean multi-edition Windows 11 ARM64 ISO with
# wimlib. No Microsoft binaries are ever committed to this repo — this step
# downloads them fresh from Microsoft's servers into build/ (gitignored).
#
# Already have a clean Windows 11 ARM64 ISO of your own (Media Creation
# Tool, uupdump.net in a browser, etc.)? Skip 01 + this script and run
# ./02b-use-existing-iso.sh /path/to/your.iso instead.
#
# Requires: aria2c, cabextract, wimlib-imagex, chntpw, genisoimage or mkisofs
#   Fedora/dnf: sudo dnf install aria2 cabextract wimlib-utils chntpw genisoimage
#   Debian/apt: sudo apt install aria2 cabextract wimtools chntpw genisoimage
#   macOS/brew: brew install aria2 cabextract wimlib  (chntpw + genisoimage
#     aren't in brew — on an immutable/atomic Linux distro, run this script
#     inside a distrobox/toolbox container instead)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh
require aria2c cabextract wimlib-imagex chntpw

if [ ! -x "$UUP_DIR/pkg/uup_download_linux.sh" ]; then
  echo "Run ./01-fetch-uup-package.sh first." >&2
  exit 1
fi

(cd "$UUP_DIR/pkg" && ./uup_download_linux.sh)

iso="$(find "$UUP_DIR/pkg/UUPs" -maxdepth 1 -name '*.iso' | head -1)"
if [ -z "$iso" ]; then
  echo "No ISO produced — check the output above for errors." >&2
  exit 1
fi

mkdir -p "$OUTPUT_DIR"
cp "$iso" "$OUTPUT_DIR/windows11-arm64-clean.iso"
echo "Clean ISO ready: $OUTPUT_DIR/windows11-arm64-clean.iso"
echo "Next: ./03-fetch-drivers.sh && ./04-extract-wims.sh"
