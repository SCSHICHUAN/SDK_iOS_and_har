#!/usr/bin/env bash
# Build Assimp static lib for macOS (host).
# Usage:
#   ./app/core/scripts/build_assimp_mac.sh [assimp_src]
#
# Default assimp_src: /Users/shichuan/Documents/code/assimp  or $ASSIMP_SRC
# Output: src/libs/assimp/mac/libassimp.a
set -euo pipefail

CORE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
REPO_ROOT="$(cd "${CORE_DIR}/../.." && pwd)"
ASSIMP_SRC="${1:-${ASSIMP_SRC:-/Users/shichuan/Documents/code/assimp}}"
OUT_DIR="${REPO_ROOT}/src/libs/assimp/mac"
BUILD_DIR="${REPO_ROOT}/debug/third_party/assimp-mac"
JOBS="$(sysctl -n hw.ncpu 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"

if [[ ! -f "${ASSIMP_SRC}/CMakeLists.txt" ]]; then
  echo "Assimp source not found: ${ASSIMP_SRC}" >&2
  echo "Pass path as 1st arg, or export ASSIMP_SRC=..." >&2
  exit 1
fi

echo "==> Assimp macOS static lib"
echo "    src:  ${ASSIMP_SRC}"
echo "    out:  ${OUT_DIR}/libassimp.a"

rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}" "${OUT_DIR}"

cmake -S "${ASSIMP_SRC}" -B "${BUILD_DIR}" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_OSX_ARCHITECTURES="$(uname -m)" \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=13.0 \
  -DBUILD_SHARED_LIBS=OFF \
  -DASSIMP_BUILD_TESTS=OFF \
  -DASSIMP_BUILD_SAMPLES=OFF \
  -DASSIMP_BUILD_ASSIMP_TOOLS=OFF \
  -DASSIMP_INSTALL=OFF \
  -DASSIMP_WARNINGS_AS_ERRORS=OFF \
  -DASSIMP_INJECT_DEBUG_POSTFIX=OFF \
  -DASSIMP_BUILD_ZLIB=OFF \
  -DASSIMP_BUILD_MINIZIP=OFF

cmake --build "${BUILD_DIR}" --config Release -j"${JOBS}"

ART="$(find "${BUILD_DIR}" -name 'libassimp.a' | head -n 1 || true)"
if [[ -z "${ART}" || ! -f "${ART}" ]]; then
  echo "libassimp.a not found under ${BUILD_DIR}" >&2
  find "${BUILD_DIR}" -name 'libassimp*' | head -20 >&2 || true
  exit 1
fi

cp -f "${ART}" "${OUT_DIR}/libassimp.a"
echo "✅ ${OUT_DIR}/libassimp.a"
ls -lh "${OUT_DIR}/libassimp.a"
file "${OUT_DIR}/libassimp.a" || true
