#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="${OUTPUT_APP:-GO Reader.app}"
mkdir -p .build
# Sign in a temporary directory before copying to synced Documents.
stage=$(mktemp -d)/"GO Reader.app"
mkdir -p "$stage/Contents/MacOS"
swiftc -swift-version 5 -target arm64-apple-macosx14.0 -module-cache-path .build/modules -parse-as-library Reader.swift FamilyReview.swift Appraisals.swift Grid.swift Capture.swift App.swift -o "$stage/Contents/MacOS/Reader"
mkdir -p "$stage/Contents/Resources"
python3 build_review.py "$stage/Contents/Resources/FamilyReview.html"
cp Info.plist "$stage/Contents/"
codesign --force --sign - "$stage"
codesign --verify "$stage"
ditto --norsrc "$stage" "$app"
codesign --verify "$app"
