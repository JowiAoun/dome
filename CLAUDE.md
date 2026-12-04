# CLAUDE.md — agent guide for this repo

## Never write `cmd | grep -q` in a system script

`system/lib.sh` sets `pipefail`, and `grep -q` exits at the **first match** —
which can SIGPIPE a writer that still has output to produce. The pipeline then
returns 141, so **a successful match is reported as a failure**. It is a race
against the writer's buffering, not a size threshold: `apt-cache policy <pkg>`
prints six lines and still loses it.

This has already shipped twice (`system/25-memory.sh` silently skipped its whole
zram section; `system/20-kernel.sh` would have left a fresh machine on the GA
kernel). `shellcheck` and `nix eval` both pass on it, and the script still
exits 0 — it just does the wrong thing and logs a plausible reason.

Use the `out_matches` helper in `system/lib.sh`: capture the output first, then
match it. A herestring is backed by a temp file, so there is no writer left to
hang up on.

```bash
out_matches "$(lsblk -no TYPE --inverse "$src")" -x crypt     # not: lsblk … | grep -qx crypt
out_matches "$out" -E '^(Hit|Get):'                           # not: printf … | grep -qE …
[ -n "$(find "$d" -name foo)" ]                               # not: find … | grep -q .
```

Related helper: **`install_conf <path> <content>`** writes a config file only
when it differs, honours `DRY_RUN`, and returns 0 when it changed something —
so use `if install_conf …; then <reload>; fi` and reload only when needed. Both
helpers are covered by `tests/test-lib.sh`; run `make test` after touching
`lib.sh`.

## Never write a bare number into `dconf.settings`

Same failure shape as above — everything passes and the setting does nothing.
home-manager types a plain Nix integer as **int32**. If the GSettings schema
declares any other numeric type, dconf stores the value and `dconf read` shows it
back, but GSettings type-checks on read, **silently falls back to the schema
default**, and the app keeps its old behaviour. `nix build` passes, activation
passes, `dconf read` looks right, nothing warns.

Measured on `org.gnome.mutter check-alive-timeout`, whose schema type is `u`:

```bash
dconf write /org/gnome/mutter/check-alive-timeout 30000
gsettings get org.gnome.mutter check-alive-timeout   # -> uint32 5000   IGNORED
dconf write /org/gnome/mutter/check-alive-timeout "uint32 30000"
gsettings get org.gnome.mutter check-alive-timeout   # -> uint32 30000  applied
```

So check the type before writing the key, and wrap anything that is not `i`:

```bash
gsettings range <schema.id> <key>        # "type u" -> needs mkUint32
```

```nix
"org/gnome/mutter".check-alive-timeout = lib.hm.gvariant.mkUint32 30000;   # home.nix
```

The generated keyfile shows the difference directly — build both ways and grep
the `hm-dconf.ini` derivation: a bare `30000` is emitted as
`check-alive-timeout=30000` (untyped, so int32), `mkUint32 30000` as
`check-alive-timeout=@u 30000`.

`lib.hm.gvariant` also has `mkUint16/64`, `mkInt16/64`, `mkDouble`, `mkUchar`,
`mkArray`, `mkTuple`, `mkVariant`, `mkDictionaryEntry` — see
`modules/desktop-shell.nix`, which builds the `aa{sv}` app-grid layout by hand.

To verify after `make home`, read the key **both ways**. They must agree; if
`gsettings` still reports the old value, the type is wrong:

```bash
dconf read /org/gnome/mutter/check-alive-timeout      # what we wrote
gsettings get org.gnome.mutter check-alive-timeout    # what the app sees
```

That second command does not work from an agent shell, where it reports the
default for every key. Read the next section before taking a mismatch as proof
of anything.

The sibling trap, documented at the Tracker setting in `modules/desktop-shell.nix`:
the dconf **path** is not the schema id lowercased with slashes. `dconf.settings`
writes wherever it is told and never validates against a schema, so a wrong path
stores a value that simply nothing reads — and it looks identical to this one.

## `gsettings get` returns the schema default in an agent shell

The check just above is the right test, and here it misfires in the direction
that costs the most time: **every** `gsettings get` in these sessions reports
the schema default, so every key looks like the typing bug.

Measured on two keys this repo sets and that visibly work on the desktop:

```bash
dconf read    /org/gnome/desktop/interface/color-scheme   # 'prefer-dark'
gsettings get org.gnome.desktop.interface color-scheme    # 'default'     WRONG
dconf read    /org/gnome/mutter/check-alive-timeout       # uint32 30000
gsettings get org.gnome.mutter check-alive-timeout        # uint32 5000   WRONG
```

`LD_LIBRARY_PATH` is why. Until 2026-11-22 the zsh and bash setup exported Nix
store paths on it, including `glib-2.86.1/lib`. Now only the Nix Python gets
them (`wheelLibs` in `modules/python.nix`), and nothing it starts inherits them,
but a session started before that, or from a shell that still has the old
value, carries them. Then even `/usr/bin/gsettings` loads **Nix's** libgio instead
of Ubuntu's (2.80.0-6ubuntu3.9), and Nix's libgio searches its own store path
for GIO modules. It therefore never finds
`/usr/lib/x86_64-linux-gnu/gio/modules/libdconfsettings.so`, and with no dconf
module GSettings falls back to its in-memory backend: every read is the schema
default, exit code 0, no warning. `GSETTINGS_BACKEND=dconf` does not help,
because naming a backend does not make its module findable.

On the 2026-11-21 pin it is worse than a wrong value: Nix's glib 2.90.0 needs
`GLIBC_2.43` and Ubuntu 24.04 has 2.39, so `gsettings`, `dconf`, `gio`,
`flatpak` and `/usr/bin/python3` with `gi` fail to start under that path
(measured 2026-11-22).

Two invocations do work. Prefer the first, which keeps Ubuntu's glib with
Ubuntu's module rather than loading a 2.80 module into 2.86:

```bash
env -u LD_LIBRARY_PATH /usr/bin/gsettings get org.gnome.mutter check-alive-timeout
GIO_EXTRA_MODULES=/usr/lib/x86_64-linux-gnu/gio/modules gsettings get org.gnome.mutter check-alive-timeout
```

`dconf read` is unaffected, and `gnome-shell`, `gsd-media-keys` and the rest of
the session load Ubuntu's glib normally. So a value `dconf read` shows is a
value the desktop sees, and the type check above only means something once you
have confirmed `gsettings` can read a key you already know is applied.

This has burned one investigation already: two correctly written GNOME custom
keybindings in `modules/obs.nix` looked ignored because `gsettings` reported an
empty string for both.

## Never subtract a systemd `*TimestampMonotonic` from `/proc/uptime`

Third instance of the same shape: it type-checks, it runs, the arithmetic is
right, and the answer is wrong by a day. **This laptop suspends, and those two
numbers are different clocks.**

```
/proc/uptime                    CLOCK_BOOTTIME    counts time spent suspended
ActiveEnterTimestampMonotonic   CLOCK_MONOTONIC   does NOT
```

Their difference is therefore not an age — it is an age **plus every second the
machine has ever spent in s2idle**. Measured on a transient scope created two
seconds earlier, after 24 h of suspend across 39 h of uptime:

```bash
systemctl --user show <unit> -p ActiveEnterTimestampMonotonic --value   #  55279 s
awk '{print $1}' /proc/uptime                                           # 142199 s
#                                                        difference -> 86920 s   (24 h, not 2 s)
```

Anything gated on "has this been around longer than N" then fires **immediately
and always**, on the freshest possible object. `modules/vinegar.nix` reaps
leftover Roblox sandboxes on exactly that test; written this way it would have
killed every new session during the game's own startup window, and the log line
explaining the kill would have looked perfectly reasonable.

Use wall time on both sides — `ActiveEnterTimestamp` (not `…Monotonic`) against
`date +%s`. Both read the same clock, so they agree, and an NTP step only skews
the result by seconds:

```bash
started="$(systemctl --user show "$unit" -p ActiveEnterTimestamp --value)"
age=$(( $(date +%s) - $(date -d "$started" +%s) ))
```

The general rule: on this machine, uptime is **not** awake-time. Any duration
built from two sources needs both to agree about suspend before the subtraction
means anything.

Instructions for AI agents (Claude Code and the like) working in this dotfiles
repository. This file is loaded into agent context automatically, so keep it
short and factual. For a full tour, read `README.md`; the machine is configured
with Nix + home-manager (`home.nix`, `modules/`) plus imperative system steps in
`system/`.

## Making an installed program show up as a desktop app

When the user asks to **"make a desktop app"**, "add \<X\> to the launcher / app
grid", "make \<X\> show up when I search", or otherwise turn a program they
installed by hand into a first-class application, **use the `mkdesktop` helper** —
do not hand-write a `.desktop` file from scratch. That is the exact mistake this
tool exists to prevent (an invalid `Exec` is silently dropped from GNOME search).

- Source: `modules/mkdesktop.sh`. Installed on `PATH` as `~/.local/bin/mkdesktop`
  after `make home` (run it via `bash modules/mkdesktop.sh` if not yet installed).
- It applies to anything that did **not** come from `apt`/`.deb`, `snap` or
  `flatpak` — a downloaded binary, an AppImage, an extracted tarball. Those
  formats register their own launcher entry; a bare download ships none (or a
  broken one), so it never appears in search and only runs by double-clicking.

```bash
mkdesktop <path-to-binary> --name "<Display Name>" [--icon <file>] [--categories "Game;"]
```

`mkdesktop` writes a valid `~/.local/share/applications` entry with absolute
`Exec`/`Path`/`Icon`, auto-detects an icon sitting next to the binary, validates
the entry, and refreshes the app database so search picks it up immediately.

**Example** — an Obsidian AppImage the user downloaded to `~/Applications`:

```bash
mkdesktop ~/Applications/Obsidian.AppImage --name "Obsidian" --icon ~/Applications/obsidian.png
```

**First check whether the app already has a launcher, and search
`/usr/local/share` when you do.** A generic-cog icon does *not* mean there is no
entry — an entry whose `Icon=` names a theme icon that was never installed looks
identical to no entry at all. `mkdesktop` writes a different desktop **id**, so
it does not replace such an entry, it **adds a second one**, and the user gets
two icons in the app grid (this happened with Qt Creator: three).

```bash
grep -rl <binary-name> /usr/share/applications /usr/local/share/applications \
                       ~/.local/share/applications /var/lib/snapd/desktop/applications
```

`/usr/local/share/applications` is the one people forget and is exactly where a
vendor installer run under `sudo` writes — the Qt online installer does. If an
entry exists and only its icon is broken, fix the **icon** (put the file where
the entry's `Icon=` name resolves — see `system/83-qt-runtime.sh`), never write
a competing entry.

**The dash icon — the one thing `mkdesktop` cannot guess.** `StartupWMClass` is
the class the *running* window reports, and it is what makes the taskbar/dash show
the app's own icon instead of a generic placeholder. `mkdesktop` leaves it unset
and prints how to find it. If the user says the dash icon is wrong or generic
*while the app is open*, read the class off the live window and re-run with
`--wmclass`:

```bash
# Wayland:  WAYLAND_DEBUG=1 <binary> 2>&1 | grep -m1 set_app_id   # -> set_app_id("...")
# X11:      xprop WM_CLASS                                        # then click the window
mkdesktop <binary> --name "<Name>" --wmclass <value>
```

## Organising the "Show Apps" grid (folders + order)

**The user organises the grid by hand, by dragging in GNOME.** The repo only
writes a starting layout on a machine whose grid has never been set: the
`appGridSeed` activation in `modules/desktop-shell.nix` loads it when dconf has
neither `/org/gnome/shell/app-picker-layout` nor
`/org/gnome/desktop/app-folders/folder-children`. After that, `make home` never
touches the grid. It used to rewrite it on every switch, and the user lost the
same hand-made Games folder four times.

- **Never put these keys back in `dconf.settings`.** home-manager rewrites
  everything there on every switch, and resets a key when it leaves the list.
- **`appFolders` and `topLevel`** in that module are only the starting layout
  for a new machine. Editing them changes nothing on this one.
- **Asked to file an app here?** Change the live dconf keys, and read them
  first. Folders the user made have random UUID ids, for example
  `/org/gnome/desktop/app-folders/folders/<uuid>/apps`. A new folder has to be
  listed in `folder-children` too.
- **New apps land at the END of the grid.** GNOME puts anything that is not
  in a folder or the layout there, and the user files it.

**The taskbar pins work the same way.** `merge_dash_pins` in
`modules/apps.nix` lays out the dash only while
`/org/gnome/shell/favorite-apps` has never been set. After that, the user pins,
unpins and reorders in GNOME, and `pin = true` on an app means "pinned on a new
machine", not "kept pinned".

## Ricing lives in `modules/rice/`

Read `modules/rice/README.md` before changing how the desktop looks. The
three rules that are easy to miss:

- **Never move the desktop off GNOME** (Hyprland, Sway and the rest). The Duo
  support below talks to mutter, and the second screen, the touch mapping and
  the keyboard dock would all stop working.
- **Check that an extension lists GNOME 46.** nixpkgs builds the newest
  version, made for 49 and up, and GNOME 46 will not load one that leaves 46
  out. The README shows the check.
- **Enable extensions through `modules.desktopShell.extraExtensions`.** The
  enabled list is pinned, so `make home` turns off one enabled any other way.

## Zenbook Duo hardware support lives in linux-on-zenbook-duo

The dock policy, keyboard hotkeys and backlight, speaker chain, battery limit,
touchpad quirk and the PSR fix are NOT in this repo any more. They live in
`~/p/linux-on-zenbook-duo` (github.com/JowiAoun/linux-on-zenbook-duo), which
this repo consumes: `hosts/zenbook-duo/default.nix` imports its home-manager
module (flake input `zenbook-duo`, options under `zenduo.*`) and
`system/40-zenbook-duo.sh` runs its root installer with `--dev`, so the
daemons run from that checkout. Fix Duo behaviour there, never here. Daemon
edits are live after `systemctl --user restart duo-*`; when the *module* or
its options change, `nix flake update zenbook-duo` here, then `make home`.
