#!/usr/bin/env bash
# Opens the AppImage's window on a current Fedora and fails if it does not stay open.
# The self-test runs without a window on the build machine, so it cannot see a bundled
# library that is too old for a newer system's GPU driver (0.5.0 aborted that way).
# Usage: packaging/window_smoke.sh APPIMAGE   (needs docker, or ENGINE=podman)
set -euo pipefail
appimage="$(readlink -f "$1")"
"${ENGINE:-docker}" run --rm -i --security-opt label=disable \
  -v "$appimage:/IconShuffle.AppImage:ro" \
  registry.fedoraproject.org/fedora:latest bash -s <<'INSIDE'
set -euo pipefail
dnf -qy install xorg-x11-server-Xvfb mesa-dri-drivers mesa-libEGL mesa-libGL mesa-libgbm \
  libwayland-server nss alsa-lib libxkbcommon-x11 fontconfig dejavu-sans-fonts >/dev/null 2>&1
cd /tmp
/IconShuffle.AppImage --appimage-extract >/dev/null
Xvfb :9 -screen 0 1280x900x24 >/dev/null 2>&1 &
sleep 2
# Chromium's sandbox does not run as root in a container.
export DISPLAY=:9 QT_QPA_PLATFORM=xcb QTWEBENGINE_DISABLE_SANDBOX=1
status=0
timeout -k 3 15 squashfs-root/AppRun --demo >app.log 2>&1 || status=$?
if [ "$status" -ne 124 ]; then
  cat app.log
  echo "window smoke: the app exited with $status instead of staying open"
  exit 1
fi
if grep "could not find the translation file" app.log; then
  echo "window smoke: the Qt WebEngine locales are missing"
  exit 1
fi
echo "window smoke: ok"
INSIDE
