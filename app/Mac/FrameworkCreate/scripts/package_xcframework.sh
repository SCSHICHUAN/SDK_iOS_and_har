#!/usr/bin/env bash
# Build macOS Core.xcframework from host core.a
# Usage:
#   package_xcframework.sh <core.a> <public_headers_dir> <output_xcframework>
set -euo pipefail

CORE_A="${1:?core.a required}"
HEADERS_DIR="${2:?headers dir required}"
OUTPUT_XCF="${3:?output xcframework path required}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
FW_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
WORK="${FW_ROOT}/build/frameworks"
FW="${WORK}/macos/Core.framework"

rm -rf "${WORK}" "${OUTPUT_XCF}"
mkdir -p "${FW}/Headers" "${FW}/Modules" "${FW}/Resources"

cp -f "${CORE_A}" "${FW}/Core"
rm -rf "${FW}/Headers"
mkdir -p "${FW}/Headers" "${FW}/Modules"
ditto "${HEADERS_DIR}" "${FW}/Headers"
cp -f "${FW_ROOT}/Headers/Core.h" "${FW}/Headers/Core.h"
cp -f "${FW_ROOT}/Headers/module.modulemap" "${FW}/Modules/module.modulemap"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(date +%s)" "${FW_ROOT}/Info.plist" >/dev/null 2>&1 \
  || true
cp -f "${FW_ROOT}/Info.plist" "${FW}/Resources/Info.plist"
# Shallow bundle also accepts Info.plist at framework root (Xcode XCFramework).
cp -f "${FW_ROOT}/Info.plist" "${FW}/Info.plist"

if [[ ! -f "${FW}/Headers/core/core.h" ]]; then
  echo "missing public header after assemble: ${FW}/Headers/core/core.h" >&2
  exit 1
fi

xcodebuild -create-xcframework \
  -framework "${FW}" \
  -output "${OUTPUT_XCF}"

echo "XCFramework: ${OUTPUT_XCF}"
