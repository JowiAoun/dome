#!/usr/bin/env bash
# system/run.sh — orchestrates the dome system layer.
#
# Usage:  sudo bash system/run.sh [--host generic|zenbook-duo]
#         sudo bash system/run.sh --dry-run         # preview only, changes nothing
#         sudo bash system/run.sh --snapshot        # take a Timeshift snapshot first
#
# Use the FLAGS, not `DRY_RUN=1 sudo ...`: sudo's default `env_reset` strips
# environment variables set in front of it, so the variable never reaches this
# script and a "preview" would really modify the system. (`sudo DRY_RUN=1 bash
# ...` and `sudo make system DRY_RUN=1` do work — the flags just remove the trap.)
#
# Order: preflight (read-only) → Timeshift snapshot → base → kernel → GRUB,
# then 40-zenbook-duo.sh (the linux-on-zenbook-duo installer) when the host
# profile is zenbook-duo, then the host-independent extras (60 docker, 62 tailscale, 70 docker-desktop,
# 73 codex-desktop, 74 hyperframes, 75 claude-desktop, 76 openwhispr, 77 gecko-policy, 78 brave, 79 brave-policy, 80 nix-gpu,
# 81 camera, 82 flatpak, 83 qt-runtime, 85 apparmor-userns, 86 gamemode, 87 login-pin, 88 faillock,
# 96 tpm-unlock, 95 luks).
#
# 96-tpm-unlock.sh runs just before 95-luks.sh: it is gated off by default and
# only acts when tpmAutoUnlock is set, and 95-luks.sh is deliberately last
# because it is read-only by default and its whole job is to warn, so it belongs
# where the warning is still on screen at the end.

set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh

usage_text() { echo "usage: run.sh [--host <profile>] [--dry-run] [--snapshot] [--docker-desktop] [--no-claude-desktop] [--no-codex-desktop] [--no-brave] [--no-brave-policy] [--no-gecko-policy] [--no-openwhispr] [--no-hyperframes] [--gamemode|--no-gamemode] [--flatpak|--no-flatpak]"; }
usage() { die "$(usage_text)"; }

while [ $# -gt 0 ]; do
  case "$1" in
    --host)
      [ $# -ge 2 ] || die "--host needs a profile name (generic | zenbook-duo)"
      HOST="$2"; export HOST; shift 2
      ;;
    --dry-run)  DRY_RUN=1; export DRY_RUN; shift ;;
    --snapshot) SNAPSHOT=1; export SNAPSHOT; shift ;;
    --docker-desktop) DOCKER_DESKTOP=1; export DOCKER_DESKTOP; shift ;;
    --claude-desktop)    CLAUDE_DESKTOP=1; export CLAUDE_DESKTOP; shift ;;
    --no-claude-desktop) CLAUDE_DESKTOP=0; export CLAUDE_DESKTOP; shift ;;
    --codex-desktop)     CODEX_DESKTOP=1; export CODEX_DESKTOP; shift ;;
    --no-codex-desktop)  CODEX_DESKTOP=0; export CODEX_DESKTOP; shift ;;
    --brave)             BRAVE_BROWSER=1; export BRAVE_BROWSER; shift ;;
    --no-brave)          BRAVE_BROWSER=0; export BRAVE_BROWSER; shift ;;
    --brave-policy)      BRAVE_POLICY=1; export BRAVE_POLICY; shift ;;
    --no-brave-policy)   BRAVE_POLICY=0; export BRAVE_POLICY; shift ;;
    --gecko-policy)      GECKO_POLICY=1; export GECKO_POLICY; shift ;;
    --no-gecko-policy)   GECKO_POLICY=0; export GECKO_POLICY; shift ;;
    --openwhispr)        OPENWHISPR=1; export OPENWHISPR; shift ;;
    --no-openwhispr)     OPENWHISPR=0; export OPENWHISPR; shift ;;
    --hyperframes)       HYPERFRAMES=1; export HYPERFRAMES; shift ;;
    --no-hyperframes)    HYPERFRAMES=0; export HYPERFRAMES; shift ;;
    --gamemode)          GAME_MODE=1; export GAME_MODE; shift ;;
    --no-gamemode)       GAME_MODE=0; export GAME_MODE; shift ;;
    --flatpak)           FLATPAK=1; export FLATPAK; shift ;;
    --no-flatpak)        FLATPAK=0; export FLATPAK; shift ;;
    -h|--help)  usage ;;
    *) die "unknown argument: $1 ($(usage_text))" ;;
  esac
done

# Child scripts read these from the environment; export whatever we inherited too.
export DRY_RUN SNAPSHOT="${SNAPSHOT:-0}"

require_root
PROFILE="$(host_profile)"
export HOST="$PROFILE"
log "host profile: $PROFILE   dry run: $DRY_RUN"

log "── 00-preflight.sh"
bash ./00-preflight.sh

# Numbered 90 to sort last in listings, but safety demands the snapshot
# happens before anything changes.
log "── 90-timeshift.sh (pre-change snapshot)"
bash ./90-timeshift.sh

for script in 05-hostname.sh 10-apt-base.sh 20-kernel.sh 25-memory.sh 30-grub-params.sh 35-boot-services.sh 36-tmp-cleanup.sh; do
  log "── $script"
  bash "./$script"
done

if [ "$PROFILE" = zenbook-duo ]; then
  log "── 40-zenbook-duo.sh"
  bash ./40-zenbook-duo.sh
else
  log "skipping 40-zenbook-duo.sh (hardware support from linux-on-zenbook-duo) for profile '$PROFILE'"
fi

# Host-independent extras. Each one either honors a user-config.nix switch
# (docker) or detects that it has nothing to do (GPU, AppArmor), and every one
# of them logs why it is skipping — so they are safe to run unconditionally.
for script in 60-docker.sh 62-tailscale.sh 70-docker-desktop.sh 73-codex-desktop.sh 74-hyperframes.sh 75-claude-desktop.sh 76-openwhispr.sh 77-gecko-policy.sh 78-brave.sh 79-brave-policy.sh 80-nix-gpu.sh 81-camera.sh 82-flatpak.sh 83-qt-runtime.sh 84-media.sh 85-apparmor-userns.sh 86-gamemode.sh 87-login-pin.sh 88-faillock.sh 96-tpm-unlock.sh 95-luks.sh; do
  log "── $script"
  bash "./$script"
done

log "system layer complete. If GRUB or the kernel changed, reboot to apply."
