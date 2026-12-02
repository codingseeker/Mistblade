#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="${ROOT}/tools/love"
VERSION="11.5"
BASE="https://github.com/love2d/love/releases/download/${VERSION}"

usage() {
  cat <<EOF
usage: tools/setup-love.sh [--target linux|windows|macos|host] [--all]

  no flag      fetch the runtime for this host (default)
  --target X   fetch the runtime for platform X
  --all        fetch every desktop runtime into tools/love/
EOF
}

host_os() {
  uname -s 2>/dev/null || echo unknown
}

fetch() {
  local url="$1"
  local dest="$2"
  echo "Downloading ${url}"
  if command -v curl >/dev/null 2>&1; then
    curl -fL "${url}" -o "${dest}"
  else
    wget -O "${dest}" "${url}"
  fi
}

flatten_single_dir() {
  local dir="$1"
  local entries
  entries="$(find "${dir}" -mindepth 1 -maxdepth 1 | wc -l)"
  if [ "${entries}" != "1" ]; then
    return 0
  fi
  local inner
  inner="$(find "${dir}" -mindepth 1 -maxdepth 1)"
  if [ -d "${inner}" ]; then
    cp -R "${inner}/." "${dir}/"
    rm -rf "${inner}"
  fi
}

wrap_app_bundle() {
  local dir="$1"
  if [ ! -d "${dir}/love.app" ] && [ -d "${dir}/Contents" ]; then
    mkdir -p "${dir}/love.app"
    mv "${dir}/Contents" "${dir}/love.app/Contents"
  fi
}

unzip_to() {
  local archive="$1"
  local dest="$2"
  if command -v unzip >/dev/null 2>&1; then
    unzip -q -o "${archive}" -d "${dest}"
  elif command -v python3 >/dev/null 2>&1; then
    python3 -m zipfile -e "${archive}" "${dest}"
  else
    echo "need unzip or python3 to extract ${archive}" >&2
    exit 1
  fi
}

TARGET="host"
while [ "$#" -gt 0 ]; do
  case "$1" in
    --target)
      TARGET="${2:-host}"
      shift 2
      ;;
    --all)
      TARGET="all"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [ "${TARGET}" = "all" ]; then
  "$0" --target linux
  "$0" --target windows
  "$0" --target macos
  exit 0
fi

if [ "${TARGET}" = "host" ]; then
  case "$(host_os)" in
    Linux) TARGET="linux" ;;
    Darwin) TARGET="macos" ;;
    MINGW*|MSYS*|CYGWIN*|Windows_NT) TARGET="windows" ;;
    *)
      echo "unsupported host: $(host_os) (run tools/setup-love.sh on Linux, macOS or Windows)" >&2
      exit 1
      ;;
  esac
fi

if [ "${TARGET}" = "host" ] && command -v love >/dev/null 2>&1; then
  echo "System LÖVE found: $(command -v love)"
  exit 0
fi

case "${TARGET}" in
  linux|windows|macos)
    ;;
  *)
    echo "unknown target: ${TARGET} (linux, windows, macos, host, all)" >&2
    exit 1
    ;;
esac

case "${TARGET}" in
  linux)
    if [ -x "${DEST}/squashfs-root/AppRun" ]; then
      echo "LÖVE already extracted at ${DEST}/squashfs-root"
      exit 0
    fi
    mkdir -p "${DEST}"
    fetch "${BASE}/love-${VERSION}-x86_64.AppImage" "${DEST}/love.AppImage"
    chmod +x "${DEST}/love.AppImage"
    (cd "${DEST}" && ./love.AppImage --appimage-extract >/dev/null)
    rm -f "${DEST}/love.AppImage"
    echo "LÖVE ${VERSION} extracted to ${DEST}/squashfs-root"
    ;;
  macos)
    if [ -d "${DEST}/macos/love.app" ]; then
      echo "LÖVE already extracted at ${DEST}/macos/love.app"
      exit 0
    fi
    ASSET="love-${VERSION}-macos.zip"
    mkdir -p "${DEST}/macos"
    fetch "${BASE}/${ASSET}" "${DEST}/${ASSET}"
    unzip_to "${DEST}/${ASSET}" "${DEST}/macos"
    wrap_app_bundle "${DEST}/macos"
    rm -f "${DEST}/${ASSET}"
    echo "LÖVE ${VERSION} extracted to ${DEST}/macos/love.app"
    ;;
  windows)
    if [ -f "${DEST}/win64/love.exe" ]; then
      echo "LÖVE already extracted at ${DEST}/win64/love.exe"
      exit 0
    fi
    mkdir -p "${DEST}/win64"
    fetch "${BASE}/love-${VERSION}-win64.zip" "${DEST}/love-win64.zip"
    unzip_to "${DEST}/love-win64.zip" "${DEST}/win64"
    flatten_single_dir "${DEST}/win64"
    rm -f "${DEST}/love-win64.zip"
    echo "LÖVE ${VERSION} extracted to ${DEST}/win64/love.exe"
    ;;
  *)
    echo "unsupported target: ${TARGET}" >&2
    exit 1
    ;;
esac