#!/usr/bin/env bash
# Build a temporary MacPro.app for colleagues and zip it.
# The app is ad-hoc signed. Recipients open it with right-click → 打开.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../../../.." && pwd)"
PROJECT_DIR="${REPO_ROOT}/release/Mac/MacPro"
DERIVED="${PROJECT_DIR}/.derivedData-release"
OUT_DIR="${REPO_ROOT}/release/Mac/share"
APP_NAME="MacPro.app"
ZIP_PATH="${OUT_DIR}/MacPro.zip"
SCHEME="MacPro"
ARCH="$(uname -m)"

if [[ ! -d "${PROJECT_DIR}/MacPro.xcodeproj" ]]; then
  echo "Missing MacPro.xcodeproj at ${PROJECT_DIR}" >&2
  exit 1
fi

if [[ ! -d "${PROJECT_DIR}/Frameworks/Core.xcframework" ]]; then
  echo "Missing Core.xcframework. Run app/core/scripts/build_mac.sh first." >&2
  exit 1
fi

mkdir -p "${DERIVED}" "${OUT_DIR}"

echo "==> Build Release MacPro"
xcodebuild \
  -project "${PROJECT_DIR}/MacPro.xcodeproj" \
  -scheme "${SCHEME}" \
  -configuration Release \
  -destination "platform=macOS,arch=${ARCH}" \
  -derivedDataPath "${DERIVED}" \
  CODE_SIGNING_ALLOWED=YES \
  build

BUILT_APP="$(find "${DERIVED}/Build/Products/Release" -name "${APP_NAME}" -type d | head -n 1)"
if [[ -z "${BUILT_APP}" || ! -d "${BUILT_APP}" ]]; then
  echo "MacPro.app not found under ${DERIVED}/Build/Products/Release" >&2
  exit 1
fi

rm -rf "${OUT_DIR:?}/${APP_NAME}" "${ZIP_PATH}"
ditto "${BUILT_APP}" "${OUT_DIR}/${APP_NAME}"

ENTITLEMENTS="$(mktemp)"
trap 'rm -f "${ENTITLEMENTS}"' EXIT
cat > "${ENTITLEMENTS}" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "https://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>com.apple.security.app-sandbox</key>
  <true/>
  <key>com.apple.security.files.user-selected.read-write</key>
  <true/>
  <key>com.apple.security.files.bookmarks.app-scope</key>
  <true/>
</dict>
</plist>
EOF

echo "==> Ad-hoc sign ${APP_NAME}"
codesign --force --deep --sign - --options runtime --entitlements "${ENTITLEMENTS}" "${OUT_DIR}/${APP_NAME}"
codesign --verify --deep --strict "${OUT_DIR}/${APP_NAME}"

echo "==> Zip"
ditto -c -k --keepParent "${OUT_DIR}/${APP_NAME}" "${ZIP_PATH}"

echo "***** share package ready *****"
echo "app: ${OUT_DIR}/${APP_NAME}"
echo "zip: ${ZIP_PATH}"
echo "同事解压后，右键 MacPro.app，选打开。需要 Apple 芯片和 macOS 27。"
