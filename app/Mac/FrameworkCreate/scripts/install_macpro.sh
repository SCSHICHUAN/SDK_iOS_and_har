#!/usr/bin/env bash
# Force-overwrite packaged XCFramework into MacSDK + MacPro, then link in Xcode.
# Usage:
#   install_macpro.sh <Core.xcframework> [mac_sdk_out] [mac_pro_dir]
set -euo pipefail

SRC_XCF="${1:?Core.xcframework required}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../../../.." && pwd)"
SDK_OUT="${2:-${REPO_ROOT}/release/Mac/MacSDK}"
PRO_DIR="${3:-${REPO_ROOT}/release/Mac/MacPro}"
PBXPROJ="${PRO_DIR}/MacPro.xcodeproj/project.pbxproj"

if [[ ! -d "${SRC_XCF}" ]]; then
  echo "XCFramework not found: ${SRC_XCF}" >&2
  exit 1
fi

mkdir -p "${SDK_OUT}" "${PRO_DIR}/Frameworks"

rm -rf "${SDK_OUT}/Core.xcframework"
ditto "${SRC_XCF}" "${SDK_OUT}/Core.xcframework"

rm -rf "${PRO_DIR}/Frameworks/Core.xcframework"
ditto "${SRC_XCF}" "${PRO_DIR}/Frameworks/Core.xcframework"

echo "overwrite MacSDK: ${SDK_OUT}/Core.xcframework"
echo "overwrite MacPro: ${PRO_DIR}/Frameworks/Core.xcframework"

if [[ ! -f "${PBXPROJ}" ]]; then
  echo "missing Xcode project: ${PBXPROJ}" >&2
  exit 1
fi

/usr/bin/python3 - "${PBXPROJ}" <<'PY'
import pathlib, re, sys

pbx_path = pathlib.Path(sys.argv[1])
text = pbx_path.read_text()

FILE_REF = "A10000000000000000000002"
BUILD_REF = "A10000000000000000000001"
GROUP_REF = "A10000000000000000000003"

changed = False

if f"{FILE_REF} /* Core.xcframework */" not in text:
    block = (
        f"\t\t{FILE_REF} /* Core.xcframework */ = "
        "{isa = PBXFileReference; lastKnownFileType = wrapper.xcframework; "
        'name = Core.xcframework; path = Frameworks/Core.xcframework; '
        'sourceTree = "<group>"; };\n'
    )
    text = text.replace(
        "/* Begin PBXFileReference section */\n",
        "/* Begin PBXFileReference section */\n" + block,
        1,
    )
    changed = True
    print("xcode: added PBXFileReference Core.xcframework")

if f"{BUILD_REF} /* Core.xcframework in Frameworks */" not in text:
    if "/* Begin PBXBuildFile section */" not in text:
        text = text.replace(
            "/* Begin PBXFileReference section */",
            "/* Begin PBXBuildFile section */\n/* End PBXBuildFile section */\n\n/* Begin PBXFileReference section */",
            1,
        )
    block = (
        f"\t\t{BUILD_REF} /* Core.xcframework in Frameworks */ = "
        f"{{isa = PBXBuildFile; fileRef = {FILE_REF} /* Core.xcframework */; }};\n"
    )
    text = text.replace(
        "/* Begin PBXBuildFile section */\n",
        "/* Begin PBXBuildFile section */\n" + block,
        1,
    )
    changed = True
    print("xcode: added PBXBuildFile Core.xcframework")

if f"{GROUP_REF} /* Frameworks */" not in text:
    group = (
        f"\t\t{GROUP_REF} /* Frameworks */ = {{\n"
        "\t\t\tisa = PBXGroup;\n"
        "\t\t\tchildren = (\n"
        f"\t\t\t\t{FILE_REF} /* Core.xcframework */,\n"
        "\t\t\t);\n"
        "\t\t\tname = Frameworks;\n"
        '\t\t\tsourceTree = "<group>";\n'
        "\t\t};\n"
    )
    text = text.replace(
        "/* Begin PBXGroup section */\n",
        "/* Begin PBXGroup section */\n" + group,
        1,
    )
    root_pat = re.compile(
        r"(E3421A2030D94E2B00594D9A = \{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = \((\n(?:\t\t\t\t[^\n]+\n)*)\t\t\t\);)",
        re.M,
    )
    m = root_pat.search(text)
    if m and GROUP_REF not in m.group(2):
        text = (
            text[: m.start(2)]
            + m.group(2)
            + f"\t\t\t\t{GROUP_REF} /* Frameworks */,\n"
            + text[m.end(2) :]
        )
    changed = True
    print("xcode: added Frameworks group")
else:
    grp_at = text.find(f"{GROUP_REF} /* Frameworks */")
    if grp_at >= 0 and f"{FILE_REF} /* Core.xcframework */" not in text[grp_at : grp_at + 400]:
        text = text.replace(
            f"{GROUP_REF} /* Frameworks */ = {{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n",
            f"{GROUP_REF} /* Frameworks */ = {{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n"
            f"\t\t\t\t{FILE_REF} /* Core.xcframework */,\n",
            1,
        )
        changed = True
        print("xcode: added Core.xcframework into Frameworks group")

phase_pat = re.compile(
    r"(E3421A2630D94E2B00594D9A /\* Frameworks \*/ = \{\n"
    r"\t\t\tisa = PBXFrameworksBuildPhase;\n"
    r"(?:\t\t\tbuildActionMask = 2147483647;\n)?"
    r"\t\t\tfiles = \((\n(?:\t\t\t\t[^\n]+\n)*)\t\t\t\);)",
    re.M,
)
m = phase_pat.search(text)
if m and BUILD_REF not in m.group(2):
    text = (
        text[: m.start(2)]
        + m.group(2)
        + f"\t\t\t\t{BUILD_REF} /* Core.xcframework in Frameworks */,\n"
        + text[m.end(2) :]
    )
    changed = True
    print("xcode: linked Core.xcframework in Frameworks build phase")

if "$(PROJECT_DIR)/Frameworks" not in text:
    text = text.replace(
        "GENERATE_INFOPLIST_FILE = YES;\n",
        "FRAMEWORK_SEARCH_PATHS = (\n"
        '\t\t\t\t\t"$(inherited)",\n'
        '\t\t\t\t\t"$(PROJECT_DIR)/Frameworks",\n'
        "\t\t\t\t);\n"
        "\t\t\t\tGENERATE_INFOPLIST_FILE = YES;\n",
    )
    changed = True
    print("xcode: set FRAMEWORK_SEARCH_PATHS")

need_flags = '"-lassimp"' not in text or "OpenGL" not in text or '"-lc++"' not in text
if need_flags:
    flags = (
        "OTHER_LDFLAGS = (\n"
        '\t\t\t\t\t"$(inherited)",\n'
        '\t\t\t\t\t"-lc++",\n'
        '\t\t\t\t\t"-lassimp",\n'
        '\t\t\t\t\t"-lz",\n'
        '\t\t\t\t\t"-framework",\n'
        "\t\t\t\t\tOpenGL,\n"
        "\t\t\t\t);\n"
    )
    if "OTHER_LDFLAGS" in text:
        import re as _re
        text2, n = _re.subn(
            r"OTHER_LDFLAGS = \(\n(?:\t+[^\n]+\n)+?\t+\);\n",
            flags,
            text,
        )
        if n:
            text = text2
        else:
            text = text.replace("MARKETING_VERSION = 1.0;\n", "MARKETING_VERSION = 1.0;\n\t\t\t\t" + flags)
    else:
        text = text.replace("MARKETING_VERSION = 1.0;\n", "MARKETING_VERSION = 1.0;\n\t\t\t\t" + flags)
    changed = True
    print("xcode: set OTHER_LDFLAGS -lc++ -lassimp -lz OpenGL")

if "ENABLE_USER_SELECTED_FILES = readonly;" in text:
    text = text.replace(
        "ENABLE_USER_SELECTED_FILES = readonly;",
        "ENABLE_USER_SELECTED_FILES = readwrite;",
    )
    changed = True
    print("xcode: ENABLE_USER_SELECTED_FILES = readwrite")

if "src/libs/assimp/mac" not in text:
    text = text.replace(
        "MARKETING_VERSION = 1.0;\n",
        "LIBRARY_SEARCH_PATHS = (\n"
        '\t\t\t\t\t"$(inherited)",\n'
        '\t\t\t\t\t"$(PROJECT_DIR)/../../../src/libs/assimp/mac",\n'
        "\t\t\t\t);\n"
        "\t\t\t\tHEADER_SEARCH_PATHS = (\n"
        '\t\t\t\t\t"$(inherited)",\n'
        '\t\t\t\t\t"$(PROJECT_DIR)/../../../src/include",\n'
        "\t\t\t\t);\n"
        "\t\t\t\tSWIFT_OBJC_BRIDGING_HEADER = \"MacPro/MacPro-Bridging-Header.h\";\n"
        "\t\t\t\tCLANG_CXX_LANGUAGE_STANDARD = \"gnu++17\";\n"
        "\t\t\t\tGCC_PREPROCESSOR_DEFINITIONS = (\n"
        '\t\t\t\t\t"$(inherited)",\n'
        '\t\t\t\t\t"GL_SILENCE_DEPRECATION=1",\n'
        "\t\t\t\t);\n"
        "\t\t\t\tMARKETING_VERSION = 1.0;\n",
    )
    changed = True
    print("xcode: set assimp/header/bridging search paths")

if changed:
    pbx_path.write_text(text)
    print(f"xcode: updated {pbx_path}")
else:
    print("xcode: Core.xcframework already linked in project.pbxproj")
PY

rm -rf "${PRO_DIR}/.derivedData"
rm -rf "${HOME}/Library/Developer/Xcode/DerivedData"/MacPro-* 2>/dev/null || true
touch "${PRO_DIR}/MacPro.xcodeproj/project.pbxproj"
touch "${PRO_DIR}/Frameworks/Core.xcframework"

HDR="$(find "${PRO_DIR}/Frameworks/Core.xcframework" -path '*/Headers/core/core.h' | head -n 1 || true)"
if [[ -z "${HDR}" || ! -f "${HDR}" ]]; then
  echo "installed XCFramework missing Headers/core/core.h" >&2
  exit 1
fi
if ! grep -q 'core_hello_world_string' "${HDR}"; then
  echo "installed header is stale (missing core_hello_world_string): ${HDR}" >&2
  exit 1
fi

echo "xcode linked + cache cleared"
echo "public header: ${HDR}"
