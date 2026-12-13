#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p .build
python3 build_review.py .build/check.html
swiftc -swift-version 5 -module-cache-path .build/modules -parse-as-library Reader.swift FamilyReview.swift Appraisals.swift Grid.swift Tests.swift -o .build/tests
.build/tests
node cleanup_tests.js .build/check.html
