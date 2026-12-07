#!/bin/bash
# Builds AMS Hand Over (Mac) from nothing, puts it in ~/Applications and starts it.
# Usage: Tools/install.sh [Local|Release] (default Local)   Local = no iCloud entitlement, local-folder transport (until the
#        iCloud container is registered with Apple); Release = the real thing, iCloud Drive.
set -e
cd "$(dirname "$0")/.."
CONFIG="${1:-Release}"
xcodegen generate >/dev/null
rm -rf build
xcodebuild -project AMSHandOver.xcodeproj -scheme "AMSHandOverMac" -configuration "$CONFIG" -derivedDataPath build build 2>&1 | grep -E "error:|BUILD"
pkill -TERM -x "AMS Hand Over Mac" 2>/dev/null || true
sleep 1
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/AMS Hand Over Mac.app"
ditto "build/Build/Products/$CONFIG/AMS Hand Over Mac.app" "$HOME/Applications/AMS Hand Over Mac.app"
open -g "$HOME/Applications/AMS Hand Over Mac.app"
echo "AMS Hand Over ($CONFIG) is in ~/Applications and running."
