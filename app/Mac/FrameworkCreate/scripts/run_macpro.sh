#!/usr/bin/env bash
# Build MacPro and launch on this Mac.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../../../.." && pwd)"
PROJECT_DIR="${REPO_ROOT}/release/Mac/MacPro"
DERIVED="${PROJECT_DIR}/.derivedData"
SCHEME="MacPro"

if [[ ! -d "${PROJECT_DIR}/MacPro.xcodeproj" ]]; then
  echo "Missing MacPro.xcodeproj at ${PROJECT_DIR}" >&2
  exit 1
fi

mkdir -p "${DERIVED}"
echo "Building ${SCHEME}…"
xcodebuild \
  -project "${PROJECT_DIR}/MacPro.xcodeproj" \
  -scheme "${SCHEME}" \
  -configuration Debug \
  -destination "platform=macOS,arch=$(uname -m)" \
  -derivedDataPath "${DERIVED}" \
  CODE_SIGNING_ALLOWED=YES \
  build

APP_PATH="$(find "${DERIVED}/Build/Products" -name 'MacPro.app' -type d | head -n 1)"
if [[ -z "${APP_PATH}" ]]; then
  echo "MacPro.app not found under ${DERIVED}" >&2
  exit 1
fi

echo "Launching ${APP_PATH}"
open "${APP_PATH}"
echo "Launched MacPro"
