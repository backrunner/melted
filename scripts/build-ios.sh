#!/bin/sh
# SPDX-FileCopyrightText: 2026 Melted contributors
# SPDX-License-Identifier: GPL-3.0-or-later
set -eu
repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
mode=${1:-simulator}
case "$mode" in simulator|device|test) ;; *) echo "Usage: $0 [simulator|device|test]" >&2; exit 2 ;; esac
command -v xcodegen >/dev/null || { echo 'Install XcodeGen to regenerate the checked-in iOS project.' >&2; exit 1; }
python3 "$repo/scripts/generate-design-tokens.py" --check
cmp "$repo/assets/app-icon/AppIcon-iOS.png" "$repo/apps/ios/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
xcodegen generate --spec "$repo/apps/ios/project.yml"
destination='generic/platform=iOS Simulator'
action=build
signing=YES
if [ "$mode" = device ]; then
    destination='generic/platform=iOS'
    signing=NO
    if [ -n "${MELTED_IOS_TEAM:-}" ]; then signing=YES; fi
elif [ "$mode" = test ]; then
    action=test
    simulator=${MELTED_IOS_SIMULATOR_ID:-}
    if [ -z "$simulator" ]; then
        simulator=$(xcrun simctl list devices available --json | python3 -c '
import json, sys
devices = [d for runtime, values in json.load(sys.stdin)["devices"].items() if "iOS" in runtime for d in values if "iPhone" in d.get("deviceTypeIdentifier", "")]
devices.sort(key=lambda d: d["state"] != "Booted")
print(devices[0]["udid"] if devices else "")')
    fi
    [ -n "$simulator" ] || { echo 'Create an iPhone simulator in Xcode, or set MELTED_IOS_SIMULATOR_ID.' >&2; exit 1; }
    destination="platform=iOS Simulator,id=$simulator"
fi
set -- -project "$repo/apps/ios/Melted.xcodeproj" -scheme Melted \
    -destination "$destination" -derivedDataPath "$repo/build/ios" \
    "CODE_SIGNING_ALLOWED=$signing"
if [ "$mode" = device ] && [ "$signing" = YES ]; then
    set -- "$@" "DEVELOPMENT_TEAM=$MELTED_IOS_TEAM"
elif [ "$mode" != device ]; then
    set -- "$@" CODE_SIGN_IDENTITY=-
fi
if [ "$mode" = test ]; then set -- "$@" -parallel-testing-enabled NO -collect-test-diagnostics never; fi
if [ -n "${MELTED_IOS_RESULT_BUNDLE:-}" ]; then set -- "$@" -resultBundlePath "$MELTED_IOS_RESULT_BUNDLE"; fi
xcodebuild "$@" "$action"
