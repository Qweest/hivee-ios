#!/bin/bash
# Xcode Cloud runs this after cloning. It installs the pinned engine libraries, which the
# repository doesn't contain, and on a tag build takes the app version from the tag.
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/setup-engine.sh

# A tag like v0.2 sets the version shown in TestFlight and the App Store. Xcode Cloud sets the
# build number itself.
if [[ -n "${CI_TAG:-}" ]]; then
  if [[ ! "$CI_TAG" =~ ^v([0-9]+\.[0-9]+)$ ]]; then
    echo "Tag $CI_TAG is not a version like v0.2." >&2
    exit 1
  fi
  version="${BASH_REMATCH[1]}"
  sed -i '' -E "s/MARKETING_VERSION = [^;]+;/MARKETING_VERSION = $version;/" Hivee.xcodeproj/project.pbxproj
  echo "Version set to $version from tag $CI_TAG."
fi
