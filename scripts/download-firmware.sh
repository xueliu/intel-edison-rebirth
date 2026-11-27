#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
MANIFEST="${REPO_ROOT}/firmware/manifest.json"
DOWNLOAD_DIR="${REPO_ROOT}/firmware/downloads"
EXTRACT_DIR="${REPO_ROOT}/firmware/extracted"

usage() {
    cat <<EOF
Usage: $(basename "$0") <target> [--extract]

Targets (from edison-fw Scarthgap release):
  bookworm           Debian 12 (Bookworm) x86_64 full flashall image [recommended]
  yocto              Yocto 5.0.8 LTS (Scarthgap) x86_64 full flashall image
  bookworm-snapshot  Debian 12 Btrfs OTA snapshot
  yocto-snapshot     Yocto Scarthgap Btrfs OTA snapshot
  yocto-i686         Yocto Scarthgap 32-bit (i686) full flashall image
  sdk-x86_64         Cross-compile SDK installer (~1.25 GB)

Options:
  --extract          Extract the downloaded .7z archive to firmware/extracted/<target>/
EOF
}

if [[ $# -lt 1 ]] || [[ "$1" == "-h" ]] || [[ "$1" == "--help" ]]; then
    usage
    exit 0
fi

TARGET="$1"
DO_EXTRACT=false
if [[ "${2:-}" == "--extract" ]]; then
    DO_EXTRACT=true
fi

mkdir -p "${DOWNLOAD_DIR}"

INFO="$(python3 -c '
import json, sys
with open(sys.argv[1]) as f:
    m = json.load(f)
a = m["assets"].get(sys.argv[2])
if not a:
    sys.exit(1)
print(a["filename"])
print(a["url"])
print(a.get("sha256", ""))
' "${MANIFEST}" "${TARGET}")" || {
    echo "Error: Unknown target '${TARGET}'." >&2
    usage
    exit 1
}

FILENAME="$(echo "${INFO}" | sed -n '1p')"
URL="$(echo "${INFO}" | sed -n '2p')"
EXPECTED_SHA="$(echo "${INFO}" | sed -n '3p')"
DEST="${DOWNLOAD_DIR}/${FILENAME}"

if [[ -f "${DEST}" ]]; then
    echo "File already exists: ${DEST}"
else
    echo "Downloading ${FILENAME} from ${URL}..."
    curl -fSL -o "${DEST}" "${URL}"
fi

if [[ -n "${EXPECTED_SHA}" ]]; then
    echo "Verifying SHA256..."
    ACTUAL_SHA="$(sha256sum "${DEST}" | awk '{print $1}')"
    if [[ "${ACTUAL_SHA}" != "${EXPECTED_SHA}" ]]; then
        echo "ERROR: SHA256 mismatch!" >&2
        echo "  Expected: ${EXPECTED_SHA}" >&2
        echo "  Actual:   ${ACTUAL_SHA}" >&2
        exit 1
    fi
    echo "SHA256 OK: ${ACTUAL_SHA}"
fi

if [[ "${DO_EXTRACT}" == "true" ]]; then
    if [[ "${FILENAME}" != *.7z ]]; then
        echo "Skipping extract: ${FILENAME} is not a .7z archive."
        exit 0
    fi
    OUT="${EXTRACT_DIR}/${TARGET}"
    mkdir -p "${OUT}"
    echo "Extracting ${DEST} -> ${OUT}..."
    7z x -y -o"${OUT}" "${DEST}"
    echo "Extracted! Ready to flash from: ${OUT}/toFlash"
fi
