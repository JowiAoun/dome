#!/usr/bin/env bash
# 36-tmp-cleanup.sh: stop emptying /tmp before the login screen.
#
# Ubuntu's /usr/lib/tmpfiles.d/tmp.conf says "D /tmp 1777 root root 30d". The
# D makes systemd-tmpfiles-setup.service delete everything in /tmp at boot, one
# file at a time, and the login screen waits for it. /tmp is on the root disk
# here, not in RAM, and agents fill it with clones, worktrees and renders.
#
# Measured on this machine (journalctl -b <n> -u systemd-tmpfiles-setup.service
# for each boot since 2026-08-31): 0.1 s after a short session, 1 to 6 minutes
# after a few days up, 12 minutes after 11 days. On 2026-11-24 it took 28
# minutes across a forced restart. Most of that was the drive's 30 s stalls
# (linux-on-zenbook-duo docs/HARDWARE.md, V17), which a long run of small
# deletes keeps hitting.
#
# The replacement keeps the line with d for D and 3d for 30d. Nothing is
# deleted at boot. systemd-tmpfiles-clean.timer (15 minutes after boot, then
# daily) deletes whatever in /tmp nobody has used for 3 days, in the
# background. The boot-only lines in x11.conf, snapd.conf and systemd-tmp.conf
# still clear the X sockets, lock files and old PrivateTmp folders at boot.
#
# The guards: a /tmp in RAM costs nothing to empty, so it is left alone, and so
# is an /etc/tmpfiles.d/tmp.conf someone else wrote.
#
# Undo: sudo rm /etc/tmpfiles.d/tmp.conf
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh

require_root

conf=/etc/tmpfiles.d/tmp.conf
marker="# Written by dome system/36-tmp-cleanup.sh."
body="$marker
# Replaces /usr/lib/tmpfiles.d/tmp.conf: /tmp is not emptied at boot, and
# systemd-tmpfiles-clean.timer removes what nobody has used for 3 days.
d /tmp 1777 root root 3d"

if [ "$(findmnt -n -o FSTYPE --target /tmp 2>/dev/null || true)" = tmpfs ]; then
  log "/tmp is in RAM (tmpfs): emptying it costs nothing, leaving it alone"
  exit 0
fi
if [ -e "$conf" ] && ! out_matches "$(cat "$conf")" -Fx "$marker"; then
  warn "$conf was not written by dome, leaving it alone"
  exit 0
fi
if install_conf "$conf" "$body"; then
  log "/tmp is no longer emptied at boot; what nobody used for 3 days goes in the daily clean"
fi
if ! systemctl is-active --quiet systemd-tmpfiles-clean.timer; then
  warn "systemd-tmpfiles-clean.timer is not active, so nothing will clean /tmp: sudo systemctl start systemd-tmpfiles-clean.timer"
fi
log "undo with: sudo rm $conf"
