#!/bin/sh
# Refreshes what the tests know about dCore, from a copy of its repo:
#   tools/update-dcore.sh ../dcore
# Before a dCore release changes what dBag builds for, keep the old one in tests/fixtures (see tests/helper.lua).
# tests/dCore.lua, dCoreSettings.lua, dCoreWhatsNew.lua and dCoreFeedback.lua are its code, and tests/dCore-media.txt lists its pictures and
# fonts with their sizes in bytes. Neither ships with dBag.
set -e
cd "$(dirname "$0")/.."
[ -f "$1/dCore.lua" ] || { echo "Usage: tools/update-dcore.sh <dcore folder>"; exit 1; }
cp "$1/dCore.lua" tests/dCore.lua
cp "$1/Settings.lua" tests/dCoreSettings.lua
cp "$1/WhatsNew.lua" tests/dCoreWhatsNew.lua
cp "$1/Feedback.lua" tests/dCoreFeedback.lua
(cd "$1/Media" && find . -type f | sed 's|^\./||' | LC_ALL=C sort | while read -r f; do echo "$f $(wc -c < "$f" | tr -d ' ')"; done) > tests/dCore-media.txt
echo "tests now match dCore $(sed -n 's/^## Version: *//p' "$1/dCore.toc")"
