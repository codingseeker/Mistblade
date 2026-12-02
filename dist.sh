#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT="${ROOT}/builds"
LOVE="${OUT}/gem-cultivation.love"

bash "${ROOT}/tools/build-release.sh" love
mkdir -p "${OUT}"
rm -f "${OUT}/gem-cultivation.zip"
cp "${LOVE}" "${OUT}/gem-cultivation.zip"
echo "${OUT}/gem-cultivation.zip"