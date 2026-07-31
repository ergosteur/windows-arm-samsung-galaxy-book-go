#!/usr/bin/env bash
# Downloads and extracts the OEM driver pack for the Samsung Galaxy Book Go
# Snapdragon 7c Gen 2 (NP340XLA), archived at:
#   https://archive.org/details/samsung-galaxy-book-go-snapdragon-7c-gen-2-np340xla-drivers
# Not committed to this repo — third-party redistribution, fetched fresh here.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh
require curl unzip

mkdir -p "$DRIVERS_DIR"
zip_path="$DRIVERS_DIR/$DRIVER_ZIP_NAME"

echo "Downloading driver pack from archive.org..."
curl -L -o "$zip_path" "$DRIVER_ARCHIVE_URL" --progress-bar

rm -rf "$DRIVERS_DIR/extracted"
unzip -q "$zip_path" -d "$DRIVERS_DIR/extracted"

driver_root="$(find "$DRIVERS_DIR/extracted" -mindepth 1 -maxdepth 1 -type d | head -1)"
echo "Extracted $(find "$driver_root" -iname '*.inf' | wc -l) driver packages to:"
echo "  $driver_root"
echo "Next: ./04-extract-wims.sh"
