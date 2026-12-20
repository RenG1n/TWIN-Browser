#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

mkdir -p build/tests
xcrun --sdk macosx clang \
  -fobjc-arc \
  -I UI \
  -framework Foundation \
  UI/TBAddressParser.m \
  Tests/TBAddressParserSmokeTests.m \
  -o build/tests/TBAddressParserSmokeTests

build/tests/TBAddressParserSmokeTests
