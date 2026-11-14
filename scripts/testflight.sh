#!/bin/bash
# Archives Hivee and uploads it to TestFlight, signed with the Apple ID in Xcode → Settings → Accounts.
# Like Distribute App in the Organizer, Xcode raises the build number on upload when it is taken.
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
archive="$HOME/Library/Developer/Xcode/Archives/$(date +%Y-%m-%d)/Hivee $(date +%H.%M.%S).xcarchive"
printf '%s' '<plist version="1.0"><dict><key>method</key><string>app-store-connect</string><key>destination</key><string>upload</string><key>manageAppVersionAndBuildNumber</key><true/></dict></plist>' > "$work/options.plist"
scripts/setup-engine.sh
xcodebuild archive -project hivee-ios.xcodeproj -scheme hivee-ios -destination "generic/platform=iOS" -archivePath "$archive" -allowProvisioningUpdates -quiet
xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$work/options.plist" -exportPath "$work" -allowProvisioningUpdates -quiet
echo "Uploaded. The build shows in TestFlight once App Store Connect finishes processing it."
