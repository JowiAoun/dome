#!/usr/bin/env bash
# 73-codex-desktop.sh — the Codex desktop app (Linux preview).
#
# OpenAI folded the Codex app into its ChatGPT desktop app, so the package is
# called `chatgpt` and the app grid shows "ChatGPT". Codex is a tab inside it.
#
# Not a Nix package: OpenAI publishes it through its own signed apt repository,
# so it is a root-layer install like Claude Desktop next door, and it updates
# with the rest of the system on `apt upgrade`.
#
# OpenAI publishes no key file to download. The .deb's own postinst writes the
# key from a copy inside the package, so this repo keeps that same key in
# system/keys/ and checks its fingerprint before trusting it.
#
# Turn it off with `codexDesktop = false;` in user-config.nix, or for a single
# run:  sudo bash system/run.sh --no-codex-desktop
#
# Source: https://persistent.oaistatic.com/codex-app-prod/linux/deb (the repo
# the .deb's postinst registers). amd64 only.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh

require_root

KEY_SRC="$DOME_ROOT/system/keys/codex-linux-repository.asc"
# The same paths the package's postinst uses. Its postinst then finds the
# sources file already in place and leaves it alone.
KEY_PATH="/usr/share/keyrings/chatgpt-archive-keyring.gpg"
SOURCES_PATH="/etc/apt/sources.list.d/chatgpt.sources"
REPO_URL="https://persistent.oaistatic.com/codex-app-prod/linux/deb"

# The fingerprint of the "Codex Linux Repository" key in OpenAI's .deb.
EXPECTED_FPR="3BFA0E4AE8B8CC16A2D9BA684A3B4A566C4660E4"

want=0
if config_flag codexDesktop; then want=1; fi
case "${CODEX_DESKTOP:-}" in
  1) want=1 ;;
  0) want=0 ;;
esac

if [ "$want" != 1 ]; then
  log "Codex Desktop not requested, skipping (set codexDesktop = true; in user-config.nix)"
  exit 0
fi

ARCH="$(dpkg --print-architecture)"
if [ "$ARCH" != amd64 ]; then
  warn "OpenAI's Linux repo publishes amd64 only (this machine is $ARCH), skipping Codex Desktop"
  exit 0
fi

already=0
pkg_installed chatgpt && already=1

if [ "$already" = 1 ] && [ -f "$KEY_PATH" ] && [ -f "$SOURCES_PATH" ]; then
  log "Codex Desktop already installed and its apt repository is registered"
  exit 0
fi

# The install is about 1.6 GB.
avail_kb="$(df --output=avail / | tail -n1 | tr -d ' ')"
if [ "$already" != 1 ] && [ "${avail_kb:-0}" -lt 3145728 ]; then
  warn "less than 3 GiB free on /, not installing Codex Desktop"
  warn "  free some space, then re-run 'sudo make system'"
  exit 0
fi

if [ "$DRY_RUN" = 1 ]; then
  log "DRY RUN: would install the signing key, register $REPO_URL and apt-get install chatgpt"
  mark_change
  exit 0
fi

# ── signing key ──────────────────────────────────────────────────────────────
if ! command -v gpg >/dev/null 2>&1; then
  warn "gpg is not installed, so the signing key cannot be checked. Skipping Codex Desktop"
  exit 0
fi
got="$(gpg --show-keys --with-colons "$KEY_SRC" 2>/dev/null | awk -F: '$1 == "fpr" { print $10; exit }')"
if [ "$got" != "$EXPECTED_FPR" ]; then
  warn "signing key fingerprint MISMATCH in $KEY_SRC, refusing to install Codex Desktop"
  warn "  expected: $EXPECTED_FPR"
  warn "  got:      ${got:-nothing}"
  exit 0
fi

tmpkey="$(mktemp)"
# shellcheck disable=SC2064  # expand tmpkey now so the trap knows the path
trap "rm -f '$tmpkey'" EXIT
gpg --dearmor < "$KEY_SRC" > "$tmpkey"
if [ -f "$KEY_PATH" ] && cmp -s "$tmpkey" "$KEY_PATH"; then
  log "signing key already installed: $KEY_PATH"
else
  install -o root -g root -m 0644 "$tmpkey" "$KEY_PATH"
  log "signing key installed ($EXPECTED_FPR)"
  mark_change
fi

# ── repository ───────────────────────────────────────────────────────────────
if [ -f "$SOURCES_PATH" ]; then
  log "apt repository already registered: $SOURCES_PATH"
else
  log "registering OpenAI's apt repository"
  cat > "$SOURCES_PATH" <<EOF
Types: deb
URIs: $REPO_URL
Suites: stable
Components: main
Architectures: amd64
Signed-By: $KEY_PATH
EOF
  chmod 0644 "$SOURCES_PATH"
  mark_change
  FORCE_APT_UPDATE=1 apt_update
fi

# ── package ──────────────────────────────────────────────────────────────────
if [ "$already" = 1 ]; then
  log "Codex Desktop already installed, repository registered, it will update with apt"
  exit 0
fi

log "installing Codex Desktop (the ChatGPT app, preview)"
if env DEBIAN_FRONTEND=noninteractive apt-get install -y chatgpt; then
  mark_change
  log "Codex Desktop installed. Open 'ChatGPT' from the app grid, sign in, and pick Codex"
  log "new versions arrive with 'sudo apt upgrade'"
else
  warn "apt could not install chatgpt (see the output above)"
  warn "  the repository is registered; retry with: sudo apt update && sudo apt install chatgpt"
  exit 0
fi
