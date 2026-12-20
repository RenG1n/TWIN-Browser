#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

mkdir -p build/tests
xcrun --sdk macosx clang \
  -fobjc-arc \
  -I UI \
  -I Compatibility \
  -framework Foundation \
  UI/TBAddressParser.m \
  UI/TBBookmarkStore.m \
  UI/TBHistoryStore.m \
  UI/TBWebsitePreferencesStore.m \
  UI/TBBrowserTabStore.m \
  UI/TBFileDownloadManager.m \
  Compatibility/TBSiteDetector.m \
  Compatibility/TBCompatibilitySignalAnalyzer.m \
  Tests/TBAddressParserSmokeTests.m \
  -o build/tests/TBAddressParserSmokeTests

build/tests/TBAddressParserSmokeTests
