#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ "${1:-}" = "--help" ] || [ "${1:-}" = "-h" ]; then
  echo "usage: run.sh [love arguments...]"
  echo "runs the game from source with the first available love runtime"
  exit 0
fi

if command -v love >/dev/null 2>&1; then
  exec love "${ROOT}" "$@"
fi

for candidate in \
  "${ROOT}/tools/love/squashfs-root/AppRun" \
  "${ROOT}/tools/love/linux/AppRun" \
  "${ROOT}/tools/love/love.AppImage" \
  "${ROOT}/love/squashfs-root/AppRun" \
  "${HOME:-}/love/squashfs-root/AppRun" \
  "${ROOT}/tools/love/macos/love.app/Contents/MacOS/love" \
  "${ROOT}/tools/love/win64/love.exe"; do
  if [ -x "${candidate}" ]; then
    case "${candidate}" in
      */MacOS/love)
        exec "${candidate}" "${ROOT}" "$@"
        ;;
      *.exe)
        exec "${candidate}" "${ROOT}" "$@"
        ;;
      *)
        LIBDIR="$(cd "$(dirname "${candidate}")/.." && pwd)"
        if [ -d "${LIBDIR}/lib" ]; then
          export LD_LIBRARY_PATH="${LIBDIR}/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
        fi
        exec "${candidate}" "${ROOT}" "$@"
        ;;
    esac
  fi
done

echo "LÖVE 11.x not found. Install it or run tools/setup-love.sh." >&2
exit 1