#!/usr/bin/env bash
# macOS pipeline (mirror iOS):
#   1) host cmake → release/Mac/a/macos/core.a
#   2) FrameworkCreate → Core.xcframework → release/Mac/MacSDK/
#   3) install into release/Mac/MacPro/Frameworks/
#   4) build & launch MacPro
set -euo pipefail

CORE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
REPO_ROOT="$(cd "${CORE_DIR}/../.." && pwd)"
FW_CREATE="${REPO_ROOT}/app/Mac/FrameworkCreate"
PACKAGE_SCRIPT="${FW_CREATE}/scripts/package_xcframework.sh"
INSTALL_SCRIPT="${FW_CREATE}/scripts/install_macpro.sh"
MAC_A_OUT="${REPO_ROOT}/release/Mac/a"
MAC_SDK_OUT="${REPO_ROOT}/release/Mac/MacSDK"
MAC_PRO="${REPO_ROOT}/release/Mac/MacPro"
HEADERS_DIR="${REPO_ROOT}/src/include"
STAGE_XCF="${MAC_A_OUT}/.stage/Core.xcframework"
ASSIMP_A="${REPO_ROOT}/src/libs/assimp/mac/libassimp.a"
JOBS="$(sysctl -n hw.ncpu 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"
ARCH="$(uname -m)"

if [[ ! -f "${ASSIMP_A}" ]]; then
  echo "==> Assimp mac static lib missing; building"
  chmod +x "${CORE_DIR}/scripts/build_assimp_mac.sh"
  "${CORE_DIR}/scripts/build_assimp_mac.sh"
fi

echo "==> [1/4] Build core.a → release/Mac/a/macos"
CMAKE_DIR="${MAC_A_OUT}/.cmake/macos"
SLICE_DIR="${MAC_A_OUT}/macos"
mkdir -p "${SLICE_DIR}" "${CMAKE_DIR}"

cmake -S "${CORE_DIR}" -B "${CMAKE_DIR}" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_OSX_ARCHITECTURES="${ARCH}" \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=13.0 \
  -DCORE_BUILD_EXAMPLES=OFF \
  -DCORE_ENABLE_GL=ON \
  -DCMAKE_ARCHIVE_OUTPUT_DIRECTORY="${SLICE_DIR}" \
  >&2

cmake --build "${CMAKE_DIR}" --config Release -j"${JOBS}" >&2

ART="$(find "${CMAKE_DIR}" -name 'core.a' | head -n 1 || true)"
if [[ -z "${ART}" || ! -f "${ART}" ]]; then
  echo "core.a not found after build" >&2
  exit 1
fi
cp -f "${ART}" "${SLICE_DIR}/core.a"
echo "    ${SLICE_DIR}/core.a"

echo "==> [2/4] Package XCFramework"
chmod +x "${PACKAGE_SCRIPT}" "${INSTALL_SCRIPT}"
rm -rf "${STAGE_XCF}"
mkdir -p "$(dirname "${STAGE_XCF}")"

"${PACKAGE_SCRIPT}" \
  "${SLICE_DIR}/core.a" \
  "${HEADERS_DIR}" \
  "${STAGE_XCF}"

echo "==> [3/4] Install into MacSDK + MacPro"
"${INSTALL_SCRIPT}" "${STAGE_XCF}" "${MAC_SDK_OUT}" "${MAC_PRO}"
echo "    a:    ${MAC_A_OUT}/"
echo "    xc:   ${MAC_SDK_OUT}/Core.xcframework"
echo "    pro:  ${MAC_PRO}/Frameworks/Core.xcframework"

if [[ "${SKIP_RUN:-0}" == "1" ]]; then
  echo "==> [4/4] Skip run (SKIP_RUN=1)"
else
  echo "==> [4/4] Build & run MacPro"
  chmod +x "${FW_CREATE}/scripts/run_macpro.sh"
  "${FW_CREATE}/scripts/run_macpro.sh"
fi

echo "***** 🍺🍺🍺 BUILD SUCCEEDED 🍺🍺🍺 *****"
echo "    macOS pipeline done."
