#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

VERSION="$(tr -d '[:space:]' < VERSION)"
if [ -z "${VERSION}" ]; then
  echo "VERSION is empty" >&2
  exit 1
fi

OUT="${ROOT}/builds"
STAGE="${OUT}/.stage/love"
LOVE_NAME="gem-cultivation"
STAMP="202601010000.00"
PAYLOAD="main.lua conf.lua engine game assets/generated VERSION README.md"

usage() {
  cat <<EOF
usage: tools/build-release.sh [target...]

targets: love linux windows macos all (default: all)
EOF
}

have() {
  command -v "$1" >/dev/null 2>&1
}

stage_payload() {
  rm -rf "${STAGE}"
  mkdir -p "${STAGE}"
  for item in ${PAYLOAD}; do
    if [ ! -e "${ROOT}/${item}" ]; then
      echo "missing payload entry: ${item}" >&2
      exit 1
    fi
    case "${item}" in
      assets/*)
        mkdir -p "${STAGE}/assets"
        cp -R "${ROOT}/${item}" "${STAGE}/assets/"
        ;;
      *)
        cp -R "${ROOT}/${item}" "${STAGE}/"
        ;;
    esac
  done
  find "${STAGE}" -exec touch -t "${STAMP}" {} +
}

list_files() {
  (cd "${STAGE}" && find . -type f | LC_ALL=C sort)
}

pack_love() {
  local target="${OUT}/${LOVE_NAME}.love"
  rm -f "${target}"
  if have zip; then
    (cd "${STAGE}" && list_files | zip -q -X -@ "${target}")
  elif have python3; then
    (cd "${STAGE}" && list_files | python3 -m zipfile -c "${target}")
  else
    echo "neither zip nor python3 is available to pack the .love archive" >&2
    exit 1
  fi
  echo "${target}"
}

pack_tar() {
  local target="$1"
  shift
  local work="${OUT}/.stage/$1"
  shift
  rm -rf "${work}"
  mkdir -p "${work}"
  cp -R "${STAGE}/." "${work}/"
  for item in "$@"; do
    cp -R "${item}" "${work}/" 2>/dev/null || true
  done
  find "${work}" -exec touch -t "${STAMP}" {} +
  rm -f "${target}"
  if have tar; then
    tar --sort=name --owner=0 --group=0 --numeric-owner --mtime="2026-01-01 00:00:00" \
      -czf "${target}" -C "${work}" .
  else
    echo "tar is required for the linux bundle" >&2
    exit 1
  fi
  echo "${target}"
}

pack_zip_dir() {
  local target="$1"
  local dir="$2"
  rm -f "${target}"
  if have zip; then
    (cd "${dir}" && find . -type f | LC_ALL=C sort | zip -q -X -r "${target}" .)
  else
    (cd "${dir}" && find . -type f | LC_ALL=C sort | python3 -m zipfile -c "${target}")
  fi
  echo "${target}"
}

runtime_linux() {
  if [ -x "${ROOT}/tools/love/squashfs-root/AppRun" ]; then
    echo "${ROOT}/tools/love/squashfs-root"
  fi
}

runtime_windows() {
  if [ -f "${ROOT}/tools/love/win64/love.exe" ]; then
    echo "${ROOT}/tools/love/win64"
  fi
}

runtime_macos() {
  if [ -d "${ROOT}/tools/love/macos/love.app" ]; then
    echo "${ROOT}/tools/love/macos"
  fi
}

build_love() {
  mkdir -p "${OUT}"
  pack_love
}

build_linux() {
  local target="${OUT}/${LOVE_NAME}-${VERSION}-linux-x86_64.tar.gz"
  local work="${OUT}/.stage/linux"
  local runtime
  runtime="$(runtime_linux || true)"
  rm -rf "${work}"
  mkdir -p "${work}/Gem Cultivation"
  cp "${STAGE}/main.lua" "${STAGE}/conf.lua" "${STAGE}/VERSION" "${STAGE}/README.md" "${work}/Gem Cultivation/"
  cp -R "${STAGE}/engine" "${STAGE}/game" "${STAGE}/assets" "${work}/Gem Cultivation/"
  cp "${OUT}/${LOVE_NAME}.love" "${work}/Gem Cultivation/${LOVE_NAME}.love"
  cp "${ROOT}/run.sh" "${work}/Gem Cultivation/run.sh"
  chmod +x "${work}/Gem Cultivation/run.sh"
  if [ -n "${runtime}" ]; then
    mkdir -p "${work}/Gem Cultivation/love"
    cp -R "${runtime}" "${work}/Gem Cultivation/love/squashfs-root"
    echo "bundled linux runtime from ${runtime}"
  else
    echo "no local love runtime found; run tools/setup-love.sh to bundle one" >&2
  fi
  find "${work}" -exec touch -t "${STAMP}" {} +
  rm -f "${target}"
  tar --sort=name --owner=0 --group=0 --numeric-owner --mtime="2026-01-01 00:00:00" \
    -czf "${target}" -C "${work}" "Gem Cultivation"
  echo "${target}"
}

build_windows() {
  local target="${OUT}/${LOVE_NAME}-${VERSION}-windows-x86_64.zip"
  local work="${OUT}/.stage/windows/Gem Cultivation"
  local runtime
  runtime="$(runtime_windows || true)"
  rm -rf "${OUT}/.stage/windows"
  mkdir -p "${work}"
  cp "${OUT}/${LOVE_NAME}.love" "${work}/${LOVE_NAME}.love"
  cp "${ROOT}/run.bat" "${work}/run.bat"
  cp "${ROOT}/README.md" "${work}/README.md"
  if [ -n "${runtime}" ]; then
    cp -R "${runtime}/." "${work}/"
    echo "bundled windows runtime from ${runtime}"
  else
    echo "no windows runtime found; run tools/setup-love.sh on windows to bundle love.exe" >&2
  fi
  find "${work}" -exec touch -t "${STAMP}" {} +
  pack_zip_dir "${target}" "${OUT}/.stage/windows" >/dev/null
  echo "${target}"
}

build_macos() {
  local target="${OUT}/${LOVE_NAME}-${VERSION}-macos.zip"
  local work="${OUT}/.stage/macos"
  local runtime
  runtime="$(runtime_macos || true)"
  rm -rf "${work}"
  mkdir -p "${work}"
  if [ -n "${runtime}" ]; then
    cp -R "${runtime}/love.app" "${work}/Gem Cultivation.app"
  else
    mkdir -p "${work}/Gem Cultivation.app/Contents/MacOS"
    mkdir -p "${work}/Gem Cultivation.app/Contents/Resources"
  fi
  sed "s/@VERSION@/${VERSION}/g" "${ROOT}/tools/Info.plist.in" \
    > "${work}/Gem Cultivation.app/Contents/Info.plist"
  cp "${OUT}/${LOVE_NAME}.love" "${work}/Gem Cultivation.app/Contents/Resources/${LOVE_NAME}.love"
  mkdir -p "${work}/Gem Cultivation"
  cp "${STAGE}/main.lua" "${STAGE}/conf.lua" "${STAGE}/VERSION" "${STAGE}/README.md" \
    "${work}/Gem Cultivation/"
  cp -R "${STAGE}/engine" "${STAGE}/game" "${STAGE}/assets" "${work}/Gem Cultivation/"
  cp "${ROOT}/run.sh" "${work}/Gem Cultivation/run.sh"
  chmod +x "${work}/Gem Cultivation/run.sh"
  if [ -z "${runtime}" ]; then
    cat > "${work}/Gem Cultivation.app/Contents/MacOS/README.txt" <<EOF
Place the love 11.5 executable here (from the official love-11.5-macos zip)
to complete the application bundle.
EOF
    echo "no macos runtime found; app bundle needs the love executable" >&2
  fi
  find "${work}" -exec touch -t "${STAMP}" {} +
  pack_zip_dir "${target}" "${work}" >/dev/null
  echo "${target}"
}

targets=("$@")
if [ "${#targets[@]}" -eq 0 ]; then
  targets=(all)
fi

want() {
  local name="$1"
  for t in "${targets[@]}"; do
    if [ "${t}" = "${name}" ] || [ "${t}" = "all" ]; then
      return 0
    fi
  done
  return 1
}

case "${1:-all}" in
  -h|--help)
    usage
    exit 0
    ;;
esac

mkdir -p "${OUT}"
stage_payload

if want love; then
  build_love
fi
if want linux; then
  build_linux
fi
if want windows; then
  build_windows
fi
if want macos; then
  build_macos
fi

rm -rf "${OUT}/.stage"