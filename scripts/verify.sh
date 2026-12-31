#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
for script in scripts/*.sh; do bash -n "$script"; done
python3 scripts/check-source.py
python3 scripts/test-verification.py
if [[ "$(uname -s)" == "Darwin" ]]; then
  PRODUCTS=(Transom TransomLab)
  # Check the manifest too: executables from a previous build may still be on disk.
  PACKAGE_DESCRIPTION="$(xcrun swift package describe --type json)"
  python3 -c '
import json
import sys

executables = {
    product["name"] for product in json.load(sys.stdin)["products"]
    if "executable" in product["type"]
}
missing = [name for name in sys.argv[1:] if name not in executables]
if missing:
    sys.exit("Missing executable Swift package products: " + ", ".join(missing))
' "${PRODUCTS[@]}" <<< "$PACKAGE_DESCRIPTION"

  # Tests use Swift Testing (Command Line Tools ship Testing.framework but no XCTest).
  # Without Xcode, the default build system does not pass the Testing macro plugin path
  # to the frontend, so it is given explicitly when the plugin directory exists.
  TEST_ARGS=(test)
  SWIFT_PATH="$(xcrun --find swift)"
  TOOLCHAIN_PLUGINS="$(dirname "$(dirname "$SWIFT_PATH")")/lib/swift/host/plugins/testing"
  if [[ -d "$TOOLCHAIN_PLUGINS" ]]; then TEST_ARGS+=(-Xswiftc -plugin-path -Xswiftc "$TOOLCHAIN_PLUGINS"); fi
  # With no test target specified, SwiftPM builds the executable products too.
  xcrun swift "${TEST_ARGS[@]}"
  BIN_PATH="$(xcrun swift build --show-bin-path)"
  for product in "${PRODUCTS[@]}"; do
    if [[ ! -f "$BIN_PATH/$product" || ! -x "$BIN_PATH/$product" ]]; then
      echo "Missing executable Swift build output: $BIN_PATH/$product" >&2
      exit 1
    fi
  done
  python3 scripts/run-regression-tests.py
  echo "macOS build and unit tests completed. GUI/AX/WindowServer still require manual tests."
else
  swift test
  # Keep the two main.swift entry points in separate compiler invocations.
  for directory in Sources/TransomApp Sources/TransomLab; do
    find "$directory" -name '*.swift' -exec swiftc -frontend -parse {} +
  done
  echo "Linux validation: Core unit tests and Swift syntax only. NO macOS type-check/link/GUI test."
fi
