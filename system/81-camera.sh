#!/usr/bin/env bash
# 81-camera.sh: a camera app. Ubuntu 24.04's desktop ships none, so the webcam
# only works inside other apps (calls, OBS).
#
# GNOME Snapshot shows up as "Camera". It takes photos and videos, and it is the
# camera app GNOME itself ships since GNOME 45. This is Ubuntu's own build
# (gnome-snapshot 46.2 on 24.04), which matches the desktop's GNOME 46, its
# camera portal and its PipeWire. A 2 MB install with its libcamera plugin.
#
# A laptop with a Windows Hello camera lists it as a second camera. It shows a
# dark grey picture. Switch cameras in the app to get the normal one back.
#
# No switch, like 84-media.sh: a desktop with a webcam and no way to open it is
# a gap, not a preference. It skips by itself where there is no GNOME desktop.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh

require_root

if out_matches "$(cat /proc/version 2>/dev/null || true)" -i microsoft; then
  log "WSL detected, skipping the camera app (no desktop and no webcam here)"
  exit 0
fi

if ! pkg_installed gnome-shell; then
  log "no GNOME desktop here, skipping the camera app"
  exit 0
fi

ensure_pkg gnome-snapshot
