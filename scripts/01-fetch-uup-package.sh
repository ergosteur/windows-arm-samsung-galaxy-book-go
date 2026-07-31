#!/usr/bin/env bash
# Finds the latest stable Windows 11 24H2 ARM64 build via the UUP dump API
# and downloads its Linux (wimlib-based) download+convert package.
#
# Env overrides:
#   UUP_SEARCH   search string passed to uupdump's listid.php (default below)
#   UUP_EDITIONS semicolon list, url-encoded on request (default: CORE;PROFESSIONAL
#                = Home + Pro, matching a normal multi-edition MS download)
#   UUP_LANG     language pack, default en-us
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh
require curl python3 unzip

UUP_SEARCH="${UUP_SEARCH:-Windows 11 24H2 Arm64}"
UUP_EDITIONS="${UUP_EDITIONS:-CORE;PROFESSIONAL}"
UUP_LANG="${UUP_LANG:-en-us}"

mkdir -p "$UUP_DIR"

echo "Searching UUP dump for: $UUP_SEARCH"
search_json="$(curl -sG "https://api.uupdump.net/listid.php" \
  --data-urlencode "search=$UUP_SEARCH" \
  --data-urlencode "sortByDate=1")"

# Pick the newest (highest "created") non-insider build.
build_uuid="$(python3 - "$search_json" <<'PY'
import json, sys
data = json.loads(sys.argv[1])["response"]["builds"]
best = max(data.values(), key=lambda b: b["created"])
print(best["uuid"])
PY
)"

if [ -z "$build_uuid" ]; then
  echo "Could not find a matching build. Try adjusting UUP_SEARCH." >&2
  exit 1
fi

echo "Selected build uuid: $build_uuid"
curl -s "https://api.uupdump.net/listeditions.php?id=${build_uuid}&lang=${UUP_LANG}" | python3 -m json.tool

echo "Fetching download package (editions: $UUP_EDITIONS)..."
curl -s -o "$UUP_DIR/uup_package.zip" \
  -X POST \
  -d "autodl=2&updates=1&cleanup=1&netfx=0&esd=0" \
  "https://uupdump.net/get.php?id=${build_uuid}&pack=${UUP_LANG}&edition=${UUP_EDITIONS}"

rm -rf "$UUP_DIR/pkg"
unzip -oq "$UUP_DIR/uup_package.zip" -d "$UUP_DIR/pkg"
chmod +x "$UUP_DIR/pkg/uup_download_linux.sh" "$UUP_DIR/pkg/files/converter_multi" 2>/dev/null || true

echo "Package ready at $UUP_DIR/pkg — next: ./02-build-iso.sh"
