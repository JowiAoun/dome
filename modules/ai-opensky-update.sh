# Install Opensky, or update it to the newest release, in ~/Applications.
#
# Opensky (github.com/saadkamal/opensky) controls the desktop by voice or text.
# The tar.gz is used instead of the AppImage for two reasons. An AppImage
# needs libfuse2, which Ubuntu 24.04 leaves out. It also runs from a /tmp
# mount, where the AppArmor profile from system/85-apparmor-userns.sh does not
# reach, so Electron's sandbox would fail. Under ~/Applications it works.
#
# The tar.gz cannot update itself (the app shows a link instead), so run this
# again to update. Each version gets its own folder, and ~/Applications/opensky
# points at the current one.
#
# usage: opensky-update [--if-missing]
set -euo pipefail

apps="$HOME/Applications"
link="$apps/opensky"
repo="https://github.com/saadkamal/opensky"

if [ "${1:-}" = --if-missing ] && [ -x "$link/opensky" ]; then
  exit 0
fi

# The newest release, read from where GitHub's "latest" link redirects to.
latest="$(curl -fsSLI --retry 3 -o /dev/null -w '%{url_effective}' "$repo/releases/latest")"
tag="${latest##*/}"
ver="${tag#v}"
case "$ver" in
  "" | *[!0-9.]*)
    echo "opensky-update: could not read the newest version from $latest" >&2
    exit 1
    ;;
esac

dir="$apps/Opensky-$ver-linux-x64"
old="$(readlink "$link" 2>/dev/null || true)"
if [ -x "$dir/opensky" ] && [ "$old" = "$dir" ]; then
  echo "Opensky $ver is already the newest"
  exit 0
fi

file="Opensky-$ver-linux-x64.tar.gz"
tmp="$(mktemp -d)"
trap 'rm -f "$tmp/$file" "$tmp/SHA256SUMS"; rmdir "$tmp" 2>/dev/null || true' EXIT

echo "Downloading Opensky $ver (about 125 MB)"
curl -fL --retry 3 -o "$tmp/$file" "$repo/releases/download/$tag/$file"
curl -fsSL --retry 3 -o "$tmp/SHA256SUMS" "$repo/releases/download/$tag/SHA256SUMS"

# Check the download against the checksum published with the release.
want="$(awk -v f="$file" '$2 == f { print $1 }' "$tmp/SHA256SUMS")"
got="$(sha256sum "$tmp/$file" | awk '{ print $1 }')"
if [ -z "$want" ] || [ "$want" != "$got" ]; then
  echo "opensky-update: checksum does not match for $file, nothing was installed" >&2
  exit 1
fi

mkdir -p "$apps"
tar -xzf "$tmp/$file" -C "$apps"
if [ ! -x "$dir/opensky" ]; then
  echo "opensky-update: $dir/opensky is missing after unpacking" >&2
  exit 1
fi
ln -sfn "$dir" "$link"
echo "Opensky $ver installed. Open it from the app grid, or press Super+Alt+O"

if [ -n "$old" ] && [ "$old" != "$dir" ] && [ -d "$old" ]; then
  echo "The old version is still in $old. Delete it once the new one works."
fi
