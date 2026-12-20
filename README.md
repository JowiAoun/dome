# Dotfiles

Here's my development environment that works in WSL, GitHub Codespaces, and local environment.

> ⚠️ Although development and results are extremely solid, this repository will be getting pushes directly to main during development and can be very unstable, use at your own risk ⚠️

> **ASUS Zenbook Duo (2024)?** The hardware support that was built here — the
> bottom panel following the keyboard, the Fn/media row and keyboard backlight,
> speaker voicing, battery limit, palm rejection, the OLED flicker fix — now
> lives in its own repo, **[linux-on-zenbook-duo](https://github.com/JowiAoun/linux-on-zenbook-duo)**,
> installable on any Duo with no Nix and customisable feature by feature. This
> repo only consumes it: the `zenbook-duo` host profile imports its home-manager
> module, and `sudo make system` runs its installer. The moving parts here:
>
> - `system/` — idempotent root-layer scripts (`sudo make system HOST=zenbook-duo`,
>   add `DRY_RUN=1` as a make argument to preview)
> - `hosts/` + `flake.nix` — per-machine home-manager profiles
>   (`home-manager switch --flake path:.#generic` or `path:.#zenbook-duo`)
> - `install.sh` — one-command setup on a fresh Ubuntu machine

## Quick Start — pick your machine's path

| Machine | Path |
|---------|------|
| GitHub Codespaces | Enable dotfiles (below) — `bootstrap.sh` runs automatically |
| WSL / existing Linux that already has (or wants only) Nix | `./bootstrap.sh` (interactive) |
| **Fresh Ubuntu LTS machine (24.04 or 26.04) — any hardware** | `./install.sh --host generic` |
| ASUS Zenbook Duo (2024) UX8406MA | Install Ubuntu per [linux-on-zenbook-duo/docs/install](https://github.com/JowiAoun/linux-on-zenbook-duo/blob/main/docs/install/README.md), then `./install.sh --host zenbook-duo` — the system layer clones and installs the Duo support |
| Headless home server (Ubuntu Server, reached over SSH) | `./setup.sh --defaults homeserver`, then `./bootstrap.sh`. User layer only: the system layer refuses this host. `hosts/homeserver/default.nix` has the full steps |

### GitHub Codespaces
1. Go to [GitHub Settings → Codespaces](https://github.com/settings/codespaces)
2. Enable "Automatically install dotfiles" 
3. Set repository to your fork or clone of this repo
4. Create a new Codespace - setup runs automatically!

### Fresh Ubuntu machine (any hardware)
```bash
sudo apt install -y git   # the only manual prerequisite (dome's base layer also installs it)
git clone https://github.com/JowiAoun/dome.git ~/.dotfiles
cd ~/.dotfiles
./setup.sh                # guided TUI: detects the machine, picks the host
                          # profile, toggles modules, writes user-config.nix,
                          # and offers to run the full install
```
`setup.sh` detects distro/hardware/WSL/Codespaces, suggests the right
`hosts/<name>` profile (e.g. the Zenbook Duo is auto-recognized by DMI model),
seeds the module checklist from that host's committed defaults
(`hosts/<name>/setup-defaults.env` — the Duo ships with `cloud` off), and
preserves your saved choices on re-runs.

Headless/scripted alternative (same result, no prompts):
```bash
./setup.sh --defaults zenbook-duo         # write user-config.nix from host seeds
./install.sh --host zenbook-duo           # flags: --enable/--disable python,node,java,ai,cloud
```
The install runs, in order: **user-config.nix** environment re-detection, the
**system layer** (apt basics, HWE+GA kernels, GRUB os-prober — duo-only steps
are skipped on generic hosts), the official **Nix** installer, and
**home-manager** for the chosen host. Re-run any time; every step is
idempotent. Preview root-level changes with
`sudo bash system/run.sh --host <profile> --dry-run` (or
`sudo make system DRY_RUN=1`, once `build-essential` is installed). Use the flag
rather than `DRY_RUN=1 sudo …`: sudo's default `env_reset` drops the variable
before the script sees it, so that form would really apply the changes.
The system layer accepts the two LTS releases it has been checked against,
**24.04 (noble)** and **26.04 (resolute)**. Interim releases and other distros
need `FORCE=1`: they are supported for nine months, which is shorter than the
gap between provisions of this machine. Non-Ubuntu distros: only
`bootstrap.sh` applies (the system layer refuses to run without `FORCE=1`).

### WSL / existing Linux
```bash
# Install Nix
sh <(curl -L https://nixos.org/nix/install) --daemon

# Clone and setup
git clone https://github.com/JowiAoun/dome.git ~/.dotfiles
cd ~/.dotfiles
./bootstrap.sh
```

### Adding a new machine profile
1. `cp -r hosts/generic hosts/<name>` and edit it (import machine modules, set options)
2. Add `homeConfigurations.<name> = mkHome "<name>";` in `flake.nix`
3. `./install.sh --host <name>`

Machine-specific code is imported **only** by that host's profile — every
other machine never evaluates it. The Zenbook Duo profile imports nothing from
this repo at all: its hardware support comes from the
[linux-on-zenbook-duo](https://github.com/JowiAoun/linux-on-zenbook-duo) flake
input, and `system/40-zenbook-duo.sh` runs that repo's installer.

## What You Get

### Core Tools
- **Shell**: Zsh with oh-my-zsh and sensible defaults, and a nice theme using [starship](https://github.com/starship/starship)
- **Editor**: VSCode suggested extensions for each module chosen
- **Git**: Pre-configured with your details
- **Utils**: fzf, ripgrep, bat, tree, lazygit

### Development Modules (Choose During Setup)

#### Python (`modules.python = true`)
- Python 3.13 with pip
- **pyenv** for version management
- VS Code extensions: Python, Pylance, Black, Flake8

#### Node.js (`modules.node = true`) 
- Node.js v22 LTS (global) with npm and pnpm
- **nodenv** for version management
- VS Code extensions: ESLint, Prettier, TailwindCSS

#### Java (`modules.java = true`)
- JDK 21, Maven, Gradle
- VS Code Java extensions

#### AI Tools (`modules.ai = true`)
- **Claude Code**: AI coding assistant, from the official installer so it is
  always current and self-updating
- **Codex CLI** (`codex`): OpenAI's coding agent, run locally. From **npm**,
  not nixpkgs, for the same reason as Claude Code and `gcloud` — and here the
  gap is nine months rather than theoretical: `pkgs.codex` is 0.77.0 from last
  December against 0.154.0 on npm. The npm package is a launcher that pulls the
  real Rust binary as a per-platform optional dependency, so it is a download
  rather than a build. Its config (`~/.codex/config.toml`) is deliberately
  **not** managed here: approval mode, sandbox policy and model are yours
- **opencode** (`opencode`): an open-source coding agent that works with any
  model provider, OpenRouter and a local Ollama included. From **npm**
  (`@opencode/cli`, v2), like Codex, because nixpkgs is a release behind.
  Add a provider with `/connect` inside it, then pick a model with `/models`.
  The model must support tool calling. Its config
  (`~/.config/opencode/opencode.json`) and keys are yours, not this repo's.
  Update with `ai-setup`
- **Opensky** ([saadkamal/opensky](https://github.com/saadkamal/opensky)):
  controls the desktop by voice or text, with ChatGPT, Gemini or a local
  Ollama model. Installed into `~/Applications/opensky` on the first
  `make home`. Update it with `opensky-update`. **Super+Alt+O** opens it and
  **Super+Alt+Esc** stops it. The first time it acts on the screen, GNOME asks
  to share it: turn on **Allow Remote Interaction**. The GNOME helper needs
  `gir1.2-gst-plugins-base-1.0`, which `sudo make system` installs
- **skills** ([vercel-labs/skills](https://github.com/vercel-labs/skills)): the
  open agent-skills CLI. Upstream documents `npx skills …`; this installs it
  globally instead, so it is a real `skills` command that starts instantly and
  works offline. `skills find`, `skills add <source>`, `skills ls`,
  `skills update`. It is an npm package needing Node ≥ 22.20, so this module
  installs `nodejs_22` itself when `modules.node` is off — the same derivation,
  so enabling both gives one Node, not two
- **ElevenLabs CLI** (`elevenlabs`): voices, text-to-speech and the
  Conversational AI agents from the terminal. `elevenlabs say "it worked"`
  speaks a line and plays it through whichever player is on the box (`ffplay`
  here), `elevenlabs voices search` lists your voices, and every API endpoint is
  a subcommand. Not in nixpkgs under any name, so it is the project's own static
  musl release, pinned by hash in `modules/ai.nix` (1.4.0, MIT). The binary
  writes its own shell completions at build time, so `elevenlabs <tab>` works in
  zsh. It needs an API key, which is not stored here: export
  `ELEVENLABS_API_KEY`, or put it in a `.env` file in the directory you run it
  from, which the CLI loads by itself
- **Ollama** (`ollama`): runs AI models on this machine, as a user service on
  `127.0.0.1:11434`. The app is 82 MB, and each model is its own download into
  `~/.ollama`: `ollama pull <model>`, then `ollama run <model>`. This is the CPU
  build, see `modules/ai.nix` for the GPU one. Turn it off with
  `modules.ai.ollama = false`
- **llm** (`llm`): talks to AI models from the terminal, with the OpenRouter
  plugin, so every model on openrouter.ai works. `llm chat -m openrouter/<model>`
  opens a chat, `llm -m openrouter/<model> "question"` answers once, and
  `cat file | llm -m openrouter/<model> "explain this"` reads a file. Make a key
  at openrouter.ai, then run `llm keys set openrouter`. The key stays in
  `~/.config/io.datasette.llm/keys.json`, never in this repo. `llm` keeps every
  prompt and answer in `logs.db` there, and `llm logs off` stops that
- **Claude Code keybindings** (`~/.claude/keybindings.json`): **Shift+Enter**
  inserts a newline. That needs a terminal that can encode a modified Enter —
  see the terminal module below. **Ctrl+Shift+Down** and **Ctrl+Shift+Up** jump
  to the bottom and top of a scrollback view, because the defaults are Ctrl+End
  and Ctrl+Home and this keyboard has no End key. Claude Code's own `g` and
  `shift+g` still do the same two jumps
- **Claude Code defaults**: theme dark (so a fresh machine never opens on the
  theme picker), *Show tips* off, *Use auto mode during plan* off, *Artifacts*
  off (that tool publishes a page on claude.ai), and *Copy on select* off — in
  the fullscreen TUI Claude Code runs its own mouse selection, and highlighting
  anything replaced the clipboard. Ghostty's `copy-on-select = false` covers
  the terminal's own version of that.

  The first four are `settings.json` keys; `copyOnSelect` is not in that schema
  and lives in `~/.claude.json` with the app's auth and history. Both files are
  written by Claude Code constantly, so neither can be a home-manager symlink —
  that would make the target read-only and break the app. They are merged with
  `jq` instead, every other key passed through untouched, and only when the file
  does not already agree.

  These values are **declared, not seeded**: they are re-applied on each
  `make home`, so a `/config` change to one of them lasts until then. Seeding
  only-if-missing was tried first and does not work — Claude Code materialises
  its own defaults into `settings.json` as you use it, so the key is usually
  already there holding the value you wanted changed.

#### Cloud (`modules.cloud = true`)
The heaviest module — multi-GB of SDKs for clouds a given machine may never talk
to — so it is off by default on the Duo (`hosts/zenbook-duo/setup-defaults.env`)
and on for `generic`. `doctl` is the deliberate exception that lives outside it,
in `home.nix`: one Go binary, for the DigitalOcean deploys.

- **Google Cloud CLI** (`gcloud`, plus `gsutil`, `bq`, `docker-credential-gcloud`):
  from **Google's official tarball**, not nixpkgs, for the same two reasons
  Claude Code is:
  - *Latest.* `pkgs.google-cloud-sdk` is frozen at the flake pin — 548.0.0
    against 580.0.0 upstream when this was written — and a read-only store path
    cannot update itself. The official install self-updates with
    `gcloud components update`.
  - *Components.* nixpkgs serves those through a rebuild
    (`google-cloud-sdk.withExtraComponents`) and its wrapper refuses
    `gcloud components install` outright.

  It installs to `~/.local/google-cloud-sdk` during `make home` (equally during
  `./bootstrap.sh` and `./install.sh` — all three run the same activation), and
  only when it is missing: an existing install is left alone so that updates,
  components and credentials survive. `gke-gcloud-auth-plugin` is installed with
  it, because `kubectl` is in this same module and GKE auth fails without it.
  Extra components are ordinary `gcloud components install <id>`; to have one
  reinstated on every switch, add it to `gcloudComponents` in `modules/cloud.nix`.

  `PATH` comes from `home.sessionPath` (so `gcloud` also resolves in scripts and
  non-interactive shells, and so the SDK's own `path.zsh.inc` — a bare prepend
  with no already-there check — is not sourced on every nested shell). Shell
  completion is sourced from the install. `CLOUDSDK_PYTHON` is deliberately
  **unset**: `bin/gcloud` picks the Python 3.14 bundled in the tarball, but only
  when that variable is empty.

  First run: `gcloud init`. Then e.g. `gcloud services list --enabled`.
- **AWS CLI v2**, **Azure CLI**, **OCI CLI** — from nixpkgs, pinned to the flake
- **Terraform** + `terraform-ls`, **Pulumi**
- **kubectl**, **Helm**, plus completions and the `k`/`tf`/`pu` aliases

#### Local proxy (`modules.tinyproxy = true`)
[tinyproxy](https://tinyproxy.github.io/), a small HTTP/HTTPS forward proxy, as
a user service on `127.0.0.1:8888`. Off by default, and nothing on the machine
is pointed at it until you do so, per program:

```bash
curl -x http://127.0.0.1:8888 https://example.com
http_proxy=http://127.0.0.1:8888 https_proxy=http://127.0.0.1:8888 <command>
```

- Only local clients are allowed. To share it with a phone or another box on
  the LAN, set `modules.tinyproxy.listen` and add the client to
  `modules.tinyproxy.allow` in your host file (`hosts/<name>/default.nix`)
- The access log is the journal: `journalctl --user -u tinyproxy -f`
- The config is generated from the module (`port`, `listen`, `allow`, and
  `extraConfig` for an upstream proxy or a filter file); read the live one
  with `systemctl --user cat tinyproxy`
- HTTPS is tunnelled with CONNECT, not decrypted, so the log shows the host,
  not the URL

#### Vault (`modules.vault`, on with the GNOME desktop)
An encrypted folder at `~/Vault` that locks itself and leaves no trace of its
files outside itself. [gocryptfs](https://nuetzlich.net/gocryptfs/) keeps the
files encrypted in `~/.vault`, and `~/Vault` shows them only while it is open.

```bash
vault open          # unlock it (the first run creates it) and show it in Files
vault add <file>... # move files and folders in, leaving nothing behind outside
vault close         # close everything using it, then lock it
vault status        # whether it is open, and what is using it
vault check         # test every part, repair what it can, clear leftovers
vault key           # show the master key again (asks the password)
```

Put things in with `vault add`, or in Files with **Ctrl+X** then **Ctrl+V**.
A plain drag into the vault copies, because it is another drive, and leaves
the original outside.

- **Locks itself** after 15 minutes without keyboard or mouse
  (`modules.vault.idleMinutes`), when the screen locks, before the laptop
  sleeps and at logout. Locking closes every program using a vault file first,
  so unsaved changes in a vault file are lost. Image Viewer and Text Editor
  close as a whole, because each keeps one process for all its windows
- **Hidden**: `~/Vault` is listed in `~/.hidden`, and every file in the vault
  is listed in its folder's `.hidden` as it arrives, so Files shows the vault
  as empty until you press **Ctrl+H**
- **No traces**: thumbnails are switched off while it is open, zsh and bash
  keep lines that name the vault out of history, vim writes no history for a
  vault file, VS Code keeps no local history of one, and GNOME stores no file
  metadata for it. Vault entries in Recent files (GNOME's and Text Editor's
  own) are removed the moment they are written, because GNOME's history switch
  wipes the whole list. Text Editor's drafts, LibreOffice's crash-recovery
  copies, the file chooser's last folder, and Audacity's and Xournal++'s own
  history are cleared at every lock and check. So are Brave's history and
  downloads, VS Code's Open Recent list and backups, and the clipboard.
  Kdenlive's recent projects, and its backups and autosaves of vault projects,
  go too. Once it has had a vault file, so does its cache of frames, waveforms
  and proxy copies, which it rebuilds. A file moved in leaves its preview and
  Recent entry under its old name; `vault add`
  removes them at once, and the check removes any left another way. If an app
  prints a vault file name into the system log, the check counts the lines
  (it never reads them out) and warns, with how to wipe the log
- **Kept out**: Claude Code cannot read or change the vault, through deny
  rules in `~/.claude/settings.json` that hold even in bypass mode. They cover
  its file tools and the shell commands it recognises, not a script it writes
  that opens files by itself
- **Not covered**, because it is done on purpose or happens elsewhere: copying
  a file out, screenshots and recordings, printing, uploading or sharing, and
  history Brave Sync already sent to your other devices. Pages of an open
  file can be swapped to `/swap.img`, which is inside the disk encryption.
  Nor is Kdenlive's cache of a video it saw before you moved it in: empty it
  with **Manage Cached Data** in Kdenlive
- **App history off**: VLC's recent media and "continue where you left off",
  and LibreOffice's recent documents, are switched off for every file and
  their lists emptied, because neither app can leave one folder out
- **Checks itself**: `vault check` runs every two minutes on a timer of its
  own. If the guard died or missed a screen lock, an idle spell or a sleep,
  the check locks the vault and restarts the guard. Every part of a lock or a
  clean-up runs on its own, so one failing leaves the rest working, and the
  next check retries it. systemd restarts the guard if it crashes or hangs
- **Warnings**: anything that fails shows up three ways until it is fixed: a
  critical notification, which stays on screen until you dismiss it, a red
  line at the top of every new terminal, and the list in `vault check` and
  `vault status`. It comes back every four hours while it lasts, and after a
  logout, a reboot or a wake, and a "fixed" notification replaces it once it
  works again. Something that went wrong and recovered, like a guard crash,
  stays until you have seen it in `vault check`. If the check cannot run at
  all, systemd runs a plain-shell alarm instead
- **The password** is the one thing the dotfiles cannot hold. The first
  `vault open` asks for one of at least 12 characters, twice, and creates the
  vault with four times gocryptfs's default key stretching. It then shows the
  master key and wipes it from the screen and the scrollback once you press
  Enter; `vault key` shows it again. Keep it in a password manager. Lose both
  and the files are gone
- **Clean exits**: Ctrl+C, Ctrl+D, a closed terminal or a wrong password ends
  with one sentence and puts back whatever was half done. A lock that has
  started is never stopped halfway
- `make backup` saves `~/.vault`, still encrypted. Change the password with
  `gocryptfs -passwd ~/.vault`

#### Terminal (always on, not part of `modules.apps`)
**Ghostty**, installed on every machine with a desktop — deliberately *outside*
the optional apps bundle, because it is what everything else here runs inside.

- Set as the **default terminal**, which is also what Ctrl+Alt+T opens
  (`gsd-media-keys` resolves the shortcut through
  `org.gnome.desktop.default-applications.terminal`), and what Nautilus's
  "Open in Terminal" uses. Turn that off with `modules.terminal.setDefault = false`
- Pinned to the dash; GNOME Terminal is left installed as a fallback
- Its terminfo is installed to `~/.terminfo`, because Ubuntu's ncurses has never
  heard of `xterm-ghostty` and without it every system tool (vim, htop, less)
  dies with "unknown terminal type" inside it

The reason it is Ghostty and not GNOME Terminal is Shift+Enter. VTE implements
neither the Kitty keyboard protocol nor `modifyOtherKeys`, so Shift+Enter and
Enter reach applications as the same bare CR and *nothing* can tell them apart.
That is still true on the newer LTS — checked by `strings` on both shipped
libraries, 0.76.0 on 24.04 and 0.84.0 on 26.04, neither of which mentions
either mechanism. Ghostty speaks the Kitty protocol, so the keypress arrives as
`CSI 13;2u` and Claude Code's binding fires.

#### Desktop Apps (`modules.apps = true`)
GUI software **plus the desktop wiring that makes it usable** — desktop entries,
the default browser, and the GNOME dash:

- **Brave** — pinned to the dash (in Firefox's old slot) and set as the default
  browser for `http`/`https`/`text/html`; the Firefox pin is removed (the snap
  itself is left installed)
- **Mailspring**: pinned, and set as the default mail client for `mailto:`.
  One inbox for several accounts. `modules/mailspring.nix` sets its window
  frame and theme once, and keeps its login entry working after updates
- **Discord** — pinned to the dash
- **Xournal++** — pinned to the dash; handwritten notes and PDF annotation
  with the pen; `modules/xournalpp.nix` configures how it looks
- **draw.io**, **LocalSend**, **Bruno**, **OBS Studio**, **Zoom**, **Rnote** —
  installed, not pinned
- **Jellyfin Desktop**: installed, not pinned. The player for the Jellyfin
  server on the home server
- **Audacity 4** — installed, not pinned. On 4.0.0, the Qt rewrite. The main
  nixpkgs pin still carries 3.7.7, so it comes from its own `nixpkgs-audacity`
  flake input, the same separate-pin trick Ghostty uses: `nix flake update
  nixpkgs-audacity` moves the editor and nothing else. Drop the overlay in
  `flake.nix` to fall back to the 3.7.x line
- **OBS hotkeys that work unfocused** (`modules/obs.nix`): **Ctrl+Shift+F8**
  starts and stops recording, **Ctrl+Shift+F9** pauses and resumes, and
  **Ctrl+Shift+1** and **Ctrl+Shift+2** switch scenes, from whatever window you
  are in. OBS's own global hotkeys cannot do that on Wayland, which refuses to
  let an app grab a key it does not have focus for, so these are GNOME shortcuts
  that talk to OBS over obs-websocket. The port, the password and the scene each
  key selects are all read from OBS's own files at runtime, so none of them is
  written down here and renaming a scene cannot break a shortcut
- **Stroke Glow Shadow** for OBS
  (`obs-studio-plugins.obs-stroke-glow-shadow`): stroke, glow and shadow filters
  for masked sources. `wrapOBS` hands it to OBS through `OBS_PLUGINS_PATH`, so
  nothing is written under `~/.config/obs-studio` and your scene collections are
  left alone
- **LibreOffice Draw**, **Writer** and **Calc** — installed, not pinned. Draw is
  the vector and page editor, and the one app here that opens a PDF and lets you
  edit the text inside it. Writer is for documents and Calc for spreadsheets.
  The whole suite comes as one package (~1.6 GiB, all from the binary cache),
  but only these three get app-grid icons. Impress, Base and Math are installed
  and still work (they open their own
  file types from Files, and appear under "Open With"); they are just marked
  `NoDisplay` via `hideIds` in `modules/apps.nix` so they stay out of the grid.
  Move one into that entry's `ids` to give it an icon
- **Notion**, **YouTube Music** — pinned **web apps**, see below
- **Notion Calendar**, **Figma**: web apps too, not pinned

Budget roughly **7 GiB** of disk for the set. To hold one back without
removing it from the module, name it in `appsSkip` — that is the same switch
the already-installed detection uses, so it also skips the pin and the desktop
entry:

```nix
appsSkip = [ "bruno" "obs-studio" "zoom" ];   # install later, keep the config
```

`appsSkip` lives in `user-config.nix`, which is gitignored and regenerated on a
fresh machine — so anything parked there is *held back on this machine only*
and installs normally on a clean run.

**Xournal++'s appearance.** The app is themed in two places and only one of them
is GTK's. Its window chrome already follows Yaru-dark, but the canvas, the icon
set and the colour palette are drawn by Xournal++ itself out of
`~/.config/xournalpp/settings.xml`, where the shipped defaults are a multicolour
icon set, a light-grey canvas under a dark desktop and a pure-green pen.
`modules/xournalpp.nix` installs a **Notion** colour palette (Notion's own text
colours as ink, six lifted hues as highlighters) and seeds the rest: Lucide
icons, a dark canvas, Notion-coloured selection handles, and the stroke
stabiliser, which is off in a shipped Xournal++ and is what makes handwriting
look smooth rather than shaky.

It is a **seed, not a pin** — the same contract as GNOME dark mode below.
Xournal++ rewrites that whole file every time it exits, so it cannot be a
managed symlink; the seed runs once, leaves a marker beside it, and never
touches your settings again. To take dome's look back after changing things:

```bash
rm ~/.config/xournalpp/.dome-appearance && make home
```

**Web apps.** Some services ship no Linux client at all: Notion publishes macOS
and Windows builds only (nixpkgs' `notion-app` is macOS-only, and
`notion-app-enhanced` is a third-party repackage rather than a Notion build),
and YouTube Music has never had a desktop app. For those the vendor's web app
*is* the Linux client, so the module writes a launcher that opens it with
`--app=`: its own window, no tabs or address bar, its own icon and dash pin,
using the normal browser profile so logins persist. It costs a `.desktop` file
and an icon, since the browser is already installed.

Two details that are easy to get wrong, both settled by measurement rather than
guesswork:

- **Window identity.** GNOME matches a window to its launcher via
  `StartupWMClass`. Chromium ignores `--class` on Wayland (an X11 flag) and
  derives the id from the URL — `brave-www.notion.so__-Default`, captured with
  `WAYLAND_DEBUG=1`. Get it wrong and the window shows a generic cog icon.
- **Window size.** An `--app=` window has no saved geometry the first time it
  opens, so Chromium falls back to a small default; `--start-maximized` fixes
  it.

Add anything else from nixpkgs by name, no module edits needed:

```nix
# hosts/<name>/default.nix
modules.apps.extras = [ "obsidian" "vlc" "dbeaver-bin" ];
```

Worth knowing: on Ubuntu the GNOME session does **not** have the Nix profile on
`XDG_DATA_DIRS` or `PATH`, so a plain `home.packages` GUI app is invisible to the
dash and app grid. The module works around this by copying each app's
`.desktop` entry into `~/.local/share/applications` with `Exec=` and `Icon=`
rewritten to absolute `/nix/store` paths — which is why the apps show up
immediately, with icons, and with no re-login. `extras` are installed as plain
packages and skip that rewrite.

**GPU:** Nix packages look for DRI drivers under `/run/opengl-driver`, which
Ubuntu does not have, so out of the box a Nix GUI app gets no GL driver at all —
Flutter apps (LocalSend) refuse to start with *"No GL Implementation
Available"*, and Electron apps fall back to software rendering.
`system/80-nix-gpu.sh` fixes it by installing home-manager's `non-nixos-gpu`
systemd unit, which points `/run/opengl-driver` at a Mesa build matching the Nix
closure on every boot (`/run` is a tmpfs, so a plain symlink would not survive).
It runs as part of `sudo make system` and at the end of `./install.sh`. Re-run
it after `make update`: the bundle's store path changes, and home-manager will
say *"GPU drivers require an update"* on the next switch.

**VS Code gets the same treatment**, even though `programs.vscode` (not this
module) installs it — it has the same bare `Exec=code` and themed `Icon=vscode`,
so before this it was installed but absent from the app grid entirely. Its
entries are written whenever `programs.vscode.enable` is on, apps module or not.

The default browser is set, and the dash pins are laid out, by
`~/.local/bin/apps-setup`. The pins are set up **only once**, on a machine whose
dash has never been changed. After that they are yours: pin, unpin and reorder
in GNOME, and `make home` leaves them alone. It runs during `make home`; re-run
it by hand if you activate from a TTY or over SSH, where there is no D-Bus
session to write to.

**Already have one of these from apt, snap or flatpak?** It is left completely
alone — no second copy, no pin, no change to its defaults:

```bash
./setup.sh --audit-apps       # full report: what is installed where, and what collides
./setup.sh --detect-apps      # just the names of apps already installed elsewhere
./setup.sh --sync-apps-skip   # record them in user-config.nix (install.sh does this too)
```

That writes `appsSkip = [ "brave" ];`, which drops the app from the module
entirely — no package, no desktop entry, no pin, never the default browser.
`vscode` is skippable the same way, and turns `programs.vscode` off with it.
Names you add by hand are kept. Detection only looks at system locations
(`/usr/share/applications`, snap and flatpak exports, `/usr/bin`, `/snap/bin`)
— deliberately never at the Nix profile, or the module would detect its own
installs and remove them on the next run.

`--audit-apps` also sweeps generically for the underlying failure mode: the
same `.desktop` id existing in two places, which is what puts two icons of one
app in the app grid. It reports what `gnome-shell` can actually see, so it can
tell a real duplicate from a harmless one.

Not enabled for the `generic` host profile — it also covers WSL and headless
machines.

### Renaming the machine

```nix
# user-config.nix
hostName = "LAPTOP-JA";   # empty (the default) leaves the current name alone
```

Edit the field, then apply with `sudo make system` or `./setup.sh`. There is no
prompt for it — renaming is a one-off, and `setup.sh` carries whatever is
already there through untouched. Renaming means three things, and doing only
the first is how machines end up half-renamed:

| | where | what it affects |
|---|---|---|
| static | `/etc/hostname` | `hostname`, mDNS `<name>.local`, shell prompts |
| pretty | `PRETTY_HOSTNAME` in `/etc/machine-info` | GNOME Settings → About "Device Name", the Bluetooth name |
| hosts | the `127.0.1.1` line in `/etc/hosts` | local name resolution — miss it and **every `sudo` prints "unable to resolve host" after a DNS timeout** |

The `/etc/hosts` edit keeps any other aliases on that line (and anything Docker
Desktop added), refuses to write a file that lost its `localhost` entry, and
leaves the previous copy at `/etc/hosts.dome.bak`.

Not to be confused with `hostProfile`, which selects `hosts/<name>/` — the
per-machine *configuration* profile, nothing to do with the machine's name.

### Boot time

Measured on this machine before any tuning:

```
$ systemd-analyze
7.820s (firmware) + 5.906s (loader) + 5.347s (kernel) + 7.417s (userspace) = 26.491s
```

The firmware 7.8s is ASUS's and not ours. `system/35-boot-services.sh` takes
**~5.1s off the userspace phase** by disabling two services this machine gets
nothing from — each behind a guard, so a machine where they *do* matter keeps
them:

- **`NetworkManager-wait-online` (3.78s)** sits at the top of the critical
  chain: `graphical.target` waits on `network-online.target` waits on this,
  which blocks until DHCP finishes. What actually wants that target here is
  printer discovery, firmware metadata, crash reporting and Docker — all of
  which cope with a network arriving later, which is the normal condition for a
  laptop that roams. *Guard:* an `nfs`/`cifs`/`_netdev` entry in `/etc/fstab`
  means something really does need the network first, and the wait is kept.
- **`gpu-manager` (1.32s)** is Ubuntu's hybrid-graphics arbiter, for NVIDIA
  Optimus and switchable AMD. This machine has one Intel iGPU. *Guard:* more
  than one GPU in `lspci`, or a loaded `nvidia`/`nouveau`/`amdgpu`/`radeon`
  module, and it is kept.

Both use `disable`, never `disable --now` and never `mask`: nothing running is
stopped, and anything that genuinely needs them can still start them. Undo:

```bash
sudo systemctl enable NetworkManager-wait-online.service gpu-manager.service
systemd-analyze blame | head        # after a reboot
```

`docker.service` was a further 914ms and is already gone — see
[Docker](#docker), which is now socket-activated.

**`/tmp` is not emptied at boot.** Ubuntu deletes everything in `/tmp` before
the login screen, one file at a time, and here `/tmp` is on the disk. After a
few days of agents cloning repos into it, that took 1 to 12 minutes. On
2026-11-24 it took 28, with the drive's 30 s stalls on top
([linux-on-zenbook-duo, Storage](https://github.com/JowiAoun/linux-on-zenbook-duo/blob/main/docs/HARDWARE.md#storage)).
`system/36-tmp-cleanup.sh` writes `/etc/tmpfiles.d/tmp.conf` with
`d /tmp 1777 root root 3d`: nothing is deleted at boot, and the daily
`systemd-tmpfiles-clean.timer` removes what nobody has used for 3 days.
*Guard:* a `/tmp` in RAM, or a `tmp.conf` you wrote yourself, is left alone.
Undo: `sudo rm /etc/tmpfiles.d/tmp.conf`.

**Still on the table, deliberately not done:** the initramfs is 89 MB because
Ubuntu ships `MODULES=most`. `MODULES=dep` typically takes it to 20–30 MB and is
worth another 3–5s across the loader and kernel phases. It is not automated here
because a wrong `dep` set is an unbootable machine, and that trade wants a
deliberate decision plus a verified reboot on both the HWE *and* GA kernel — not
a provisioning script doing it on your behalf.

### Memory, swap, and what happens when RAM runs out

The machine has 15 GiB of RAM shared with an iGPU that has no VRAM of its own.
Ubuntu's stock answer to filling that up is `systemd-oomd`, and its stock
answer is wrong. From this machine's journal:

```
systemd-oomd: Killed …/user@1000.service/session.slice/org.gnome.Shell@wayland.service
  due to memory pressure for /user.slice/…/user@1000.service
  being 58.86% > 50.00% for > 20s with reclaim activity
```

On Wayland gnome-shell **is** the session, so killing it takes every open
application with it and drops you at the login screen. It reads exactly like a
crash. It was reproducible by playing a heavily modded Minecraft (8 GB Java
heap, ~10 GB resident) with a browser open and then **alt-tabbing out** — which
is the tell: `systemd-oomd` picks the descendant cgroup with the *highest
pressure*, not the biggest one, and leaving a game makes the compositor
allocate (overview, thumbnails, compositing resumes) at the exact moment
nothing is free. The 10 GB game sits quiet and the compositor elects itself.

`system/25-memory.sh` fixes this in four parts. It is unconditional — there is
no switch, because it is a correctness fix rather than a preference.

**Two swap tiers.** `/etc/systemd/zram-generator.conf` adds a zstd-compressed
swap device in RAM at priority 100, sized `min(ram / 2, 8192)` MB. Anonymous
pages compress about 3:1, so it holds several GB for a fraction of that in real
memory, at RAM latency rather than a round trip through LUKS to NVMe. Behind it,
`/swap.img` grows from 4 GB to **16 GB** as genuine overflow for pages cold
enough that compressing them in RAM would be a waste of RAM.

```
NAME       TYPE       SIZE PRIO
/dev/zram0 partition  7.5G  100   <- fills first, compressed, in RAM
/swap.img  file        16G   -1   <- overflow, on the encrypted disk
```

**Reclaim tuning** in `/etc/sysctl.d/90-dome-memory.conf`, because the defaults
assume swapping means a disk: `vm.swappiness=180`, `vm.page-cluster=0` (no
pointless readahead out of RAM), `vm.watermark_boost_factor=0` (its reclaim
bursts are latency spikes) and `vm.watermark_scale_factor=125` (~190 MB of
runway ahead of an allocation instead of ~15 MB). `vm.max_map_count` is left
alone: Ubuntu already defaults it to 1048576.

**A ceiling on apps, and a floor under the desktop.**
`/etc/systemd/user/app.slice.d/` sets `MemoryHigh=12G` on `app.slice`, which is
where gnome-shell puts everything you launch. It is a *throttle*, not a limit:
past 12 GB the kernel reclaims hard from inside `app.slice` — into zram —
instead of taking pages from the session. Nothing is killed; a game that wants
more just gets slower. It also fixes oomd's aim for free, because the pressure
now shows up on an app rather than on the compositor.

**And oomd can no longer choose the desktop.** Ubuntu's 50% pressure limit is
raised to 75% (`/etc/systemd/system/user@.service.d/`), and gnome-shell is
marked `ManagedOOMPreference=omit` (`/etc/systemd/user/org.gnome.Shell@*.service.d/`),
which removes it from candidate selection entirely.

Check the result:

```bash
swapon --show      # zram0 at prio 100, /swap.img at 16G
zramctl            # ALGORITHM zstd, plus the live compression ratio
oomctl             # user@1000.service should read "Memory Pressure Limit: 75.00%"
systemctl --user show app.slice -p MemoryHigh          # 12G
journalctl -u systemd-oomd | grep Killed               # should stay empty
```

The one number worth tuning is `MemoryHigh`. If games feel throttled, either
raise it in `system/25-memory.sh` or close the browser first — a 10 GB game
plus ~4 GB of browser and chat genuinely does not fit under 12 GB, and the
throttle is what stops that from taking the session down with it.

### Games (GameMode)

Off by default. `gameMode = true;` in `user-config.nix` turns on both halves:

- `system/86-gamemode.sh` writes `/etc/gamemode.ini`. Ubuntu's `gamemode`
  package ships no config at all, so every setting is otherwise a compiled-in
  default. The important ones here are `igpu_desiredgov` / `igpu_power_threshold`:
  this machine's CPU and Arc graphics share **one power budget**, so pinning the
  cores to `performance` takes watts away from the GPU that is actually the
  bottleneck. GameMode backs the governor off again once the iGPU is doing the
  work, which is the correct behaviour on an integrated part.
- `modules/gaming.nix` makes the CurseForge launcher start through
  `gamemoderun`. GameMode does nothing until a process asks for it, and nothing
  on a stock Ubuntu ever does — so an installed-but-unwired `gamemode` (which is
  what you get by default) never actually runs.

  It does this by *amending* the launcher at activation rather than declaring
  its own, because `modules/apps.nix` already writes that same file to append
  `chromiumFlags` to apt-installed Electron apps. Two modules declaring one
  `.desktop` does not fail loudly — apps.nix writes a real file from an
  activation script, which silently overwrites the symlink an `xdg.dataFile`
  puts there, so the last writer wins and gamemode loses with nothing reported.
  Ordering after `appsDesktopIntegration` and prepending the wrapper keeps both
  features on the same Exec line:

  ```
  Exec=/usr/games/gamemoderun /opt/CurseForge/curseforge --enable-features=… %U
  ```

  Turning `gameMode` off is self-healing: apps.nix rewrites the entry from the
  package's own on every switch, so the prefix just stops being re-applied.

`gamemoderun` works by setting `LD_PRELOAD=libgamemodeauto.so.0`, which children
inherit, so wrapping the launcher reaches the game's JVM. `[filter] whitelist=java`
in the config is what stops the Electron launcher itself from counting — without
it, leaving the modpack browser open would hold the governor at `performance`
all day. Add another game by adding its binary name to that list.

```bash
sudo bash system/run.sh --gamemode   # or --no-gamemode, for a single run
gamemodelist                         # while a game is running
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor
```

The trade is heat, fan noise and battery while a game runs. That is why it is
opt-in.

### Docker

`docker` is **not** a Nix package here: the client is useless without a
root-owned daemon, and nixpkgs cannot give you a systemd unit, a socket, or the
`docker` group. So Docker Engine comes from the system layer instead —
`system/60-docker.sh` adds Docker's official apt repository and installs
`docker-ce`, `docker-ce-cli`, `containerd.io` and the buildx/compose plugins,
enables `docker.socket`, and adds you to the `docker` group (root-equivalent,
by design — log out and back in for it to apply):

```bash
sudo make system            # includes Docker Engine when dockerEngine = true
docker run --rm hello-world # after a re-login
```

The user layer keeps `docker-compose` (a standalone binary, works against any
reachable daemon) and adds `lazydocker` as a TUI.

**The daemon is socket-activated, not started at boot.** `dockerd` plus
`containerd` sit on ~45 MB and two always-on services for a machine that usually
has no containers running, so only `docker.socket` is enabled; the first client
connection to `/run/docker.sock` starts the engine. Nothing about using Docker
changes except that your first command after a boot takes about a second longer.

The one real consequence: a container with `restart: always` or
`unless-stopped` **no longer comes back by itself after a reboot**, because
nothing has touched the socket yet. If you want a container running from boot,
put the eager units back:

```bash
sudo systemctl enable --now docker.service containerd.service
```

**Docker Desktop** is off by default — it is a ~450 MB download that runs its
own KVM virtual machine under a separate `docker context` (`desktop-linux`),
alongside rather than instead of the native engine. Turn it on with
`dockerDesktop = true;` in `user-config.nix`, or for one run:

```bash
sudo bash system/run.sh --docker-desktop
```

### Claude Desktop

The Claude desktop app (Linux beta) is **on** by default. It is not a Nix
package — Anthropic publishes it through their own signed apt repository — so
`system/75-claude-desktop.sh` installs it at the root layer and it updates with
the rest of the system on `apt upgrade`.

The signing key's fingerprint is pinned and verified before the repository is
registered: downloading a key over TLS only proves it came from that host,
whereas a mismatch here fails loudly instead of silently becoming trusted for
every later upgrade.

It is **pinned to the dash** by the apps module, which is why that module has a
`systemPins` list: the app comes from apt rather than Nix, so it is pinned only
once the `.desktop` file is really on the machine (absent = quietly not pinned).
`install.sh` runs the system layer *before* home-manager, so on a clean
provision it is already installed by the time the pin is written. The lookup
tries the known filenames and then falls back to whichever system entry
actually launches `claude-desktop`, so a renamed entry in a future `.deb` still
gets found.

Turn it off with `claudeDesktop = false;`, or for one run:

```bash
sudo bash system/run.sh --no-claude-desktop
```

### Codex Desktop

OpenAI's Codex app is **on** by default. OpenAI folded it into the ChatGPT
desktop app (Linux preview), so the package is `chatgpt` and the app grid shows
**ChatGPT**. Codex is inside it. `system/73-codex-desktop.sh` installs it from
OpenAI's signed apt repository, so it updates with `sudo apt upgrade` like
Claude Desktop.

OpenAI publishes no key file to download, so the key is kept in
`system/keys/codex-linux-repository.asc` (copied out of OpenAI's `.deb`), and
the script checks its fingerprint before trusting it. It is not pinned to the
dash. It lands at the end of the app grid.

Turn it off with `codexDesktop = false;`, or for one run:

```bash
sudo bash system/run.sh --no-codex-desktop
```

These switches live outside `modules` in `user-config.nix`, because the root
layer reads them with `sed` rather than through Nix:

```nix
dockerEngine = true;        # Docker Engine (CE)
tailscale = true;           # Tailscale from its apt repo; joins nothing until `tailscale up`
dockerDesktop = false;      # Docker Desktop GUI
claudeDesktop = true;       # Claude desktop app (beta)
codexDesktop = true;        # Codex, inside OpenAI's ChatGPT app (preview)
openWhispr = true;          # OpenWhispr dictation, from its GitHub release (~1 GB)
hyperframes = true;         # HyperFrames Studio, videos from HTML, from its .deb (~650 MB)
braveBrowser = true;        # Brave from Brave's apt repo, not nixpkgs
braveManagedPolicy = true;  # Leo, Wallet, Rewards, VPN, News, Web Discovery off
geckoPolicy = true;         # Firefox + Thunderbird: middle-click autoscroll, as policy
flatpak = true;             # Flatpak + the Flathub remote, system-wide
```

Each has a matching one-run override on `system/run.sh` — `--no-brave`,
`--no-brave-policy`, `--no-gecko-policy`, `--no-openwhispr`, `--no-hyperframes`,
`--no-claude-desktop`, `--no-codex-desktop`, `--no-flatpak`.

### Flatpak

`system/82-flatpak.sh` installs Flatpak, registers **Flathub** system-wide, and
installs whatever `flatpakApps` names:

```nix
flatpak = true;                                  # the tooling and the remote
flatpakApps = [ "com.spotify.Client" ];          # apps, by application id
```

On by default, and by itself that costs ~20 MB and downloads no apps — the list
is empty until you put something in it. `flatpak search <name>` finds an id.

It is the **fourth** way this machine can install a GUI app, so the obvious
question is when to reach for it. Nix first (`modules.apps`, pinned and
declarative), apt for anything needing root plumbing or its own update stream
(Docker, Brave, Claude Desktop), and Flatpak for the case neither covers: a
sandboxed vendor build of something nixpkgs does not have, or has too old, that
you would otherwise download as a tarball into `~/Applications`. Snap is left to
whatever Ubuntu already shipped.

Three details worth knowing, in the order they will surprise you:

- **A newly installed app is missing from the app grid until you log out and
  back in.** Flatpak's exports reach GNOME through `XDG_DATA_DIRS`, and the
  package extends that variable in exactly two places — `/etc/profile.d/flatpak.sh`
  and the systemd user-environment generator `60-flatpak` (both verified with
  `dpkg -c`). Both run when a **session starts**, so neither can reach the
  gnome-shell that is already running. The first install after enabling this is
  the only one affected; later ones appear immediately.
- **It is installed `--system`, not `--user`**, which puts it in
  `/var/lib/flatpak/exports/share/applications` — exactly where
  `setup.sh --sync-apps-skip` and `modules/apps.nix` already look. So a Flatpak
  of something the apps module also knows lands in `appsSkip` on the next run,
  and Nix never installs a second copy or takes over its launcher. A `--user`
  install would be invisible to half of that.
- **Every `sudo make system` runs `flatpak update`**, for the same reason Brave
  does its own upgrade: nothing on this machine updates Flatpaks on a schedule.
  GNOME Software would, in the background, but it is not installed here.

Turning it off is *not* an uninstall — it stops dome adding remotes and apps and
leaves the existing install alone, because `apt remove flatpak` would orphan
gigabytes of already-installed runtimes and apps. Remove it yourself if that is
really what you want:

```bash
sudo bash system/run.sh --no-flatpak       # one run
sudo apt remove --purge flatpak            # deletes installed apps too
```

The GNOME Software plugin (`gnome-software-plugin-flatpak`) is installed **only
if GNOME Software already is** — without the plugin that store silently omits
every Flatpak, but pulling in a whole app store on a machine that does not have
one would be installing something nobody asked for.

### Brave, and why it is not a Nix package

`flake.lock` freezes nixpkgs at whatever commit it was last bumped to, so every
Nix package here is exactly as old as that pin. For most tools that is a
feature. For a browser it is a liability: this machine sat on Brave 143 — a
Chromium seven months old — until sites began refusing it, and no amount of
`make home` could have changed that. Only `make update` moves the pin, and it
moves *everything* at once.

So Brave comes from Brave's own signed apt repository instead
(`system/78-brave.sh`), and **every `sudo make system` upgrades it to the newest
build Brave has published**. `braveBrowser = true;` (the default) turns it on,
and the apps module reacts by installing no Nix Brave, pinning the apt one
through `systemPins`, and pointing `$BROWSER` and the web app launchers at
`/usr/bin/brave-browser`.

Registering the repository is *not* enough on its own, which is the mistake the
first version of this made: nothing on an Ubuntu desktop runs `apt upgrade` on a
schedule, so "it will update with apt" quietly means "whenever someone
remembers". That is how a browser gets seven releases behind. The script now
refreshes Brave's index — and only Brave's, a one-second request rather than a
full `apt-get update` — and runs `apt-get install --only-upgrade` on every run,
reporting the version change.

### Brave's settings, as policy

`system/79-brave-policy.sh` writes `/etc/brave/policies/managed/dome.json`,
turning off **Leo** (the AI assistant), the **Wallet**, **Rewards/BAT**, the
**VPN** upsell, **Brave News** and **Web Discovery**.

Policy, not preferences, and the distinction is the whole point:

- The profile's `Preferences` file is the browser's own live state — it rewrites
  it on exit, so an edit there is either clobbered or fights the running browser.
  Policy is read fresh from `/etc` at every launch, applies to every profile, and
  shows in the UI as *managed by your organisation* with the control greyed out.
- **It survives updates.** Nothing in the file names a Brave version, a Chromium
  version or an install path, and Chromium *ignores* policy keys it does not
  recognise — so a key a future Brave retires becomes a silent no-op instead of
  an error. `/etc` is untouched by the `.deb`.
- It applies to **both** installs, since `/etc/brave/policies` is compiled into
  the binary — the apt Brave and the nixpkgs one alike.

Adding another setting is one line in the script. Check the spelling against the
shipped binary rather than a support page, because the polarity is not
consistent upstream (some keys are `*Disabled`, some `*Enabled`):

```bash
strings /opt/brave.com/brave/brave | grep -xE 'Brave[A-Za-z]+(Disabled|Enabled)'
```

`braveManagedPolicy = false;` removes the file again and hands the settings back
to the browser UI. Verify what is in force at `brave://policy`.

### Middle-click autoscroll, everywhere

Hold the scroll wheel down and move the mouse to pan, the way Windows does. Both
engines on this machine ship the feature and both default it **off on Linux**,
where middle click pastes the primary selection instead. Two engines, so two
mechanisms — but one behaviour, so middle click means the same thing in every
app:

| engine | apps | mechanism |
| --- | --- | --- |
| Chromium | Brave, Discord, VS Code, draw.io, Bruno, Claude Desktop, ChatGPT (Codex), OpenWhispr, CurseForge | `modules.apps.chromiumFlags` (a command-line switch) |
| Gecko | Firefox, Thunderbird | `system/77-gecko-policy.sh` (`general.autoScroll`, as policy) |

#### Chromium: `modules.apps.chromiumFlags`

```nix
chromiumFlags = [
  "--enable-features=MiddelButtonClickAutoscroll,MiddleClickAutoscroll"
  "--blink-settings=middleClickPasteAllowed=false"
];
```

**Two switches, because the first one alone is not enough.** Turning autoscroll
on does not turn the Linux middle-click paste off — Chromium does both at once,
so a middle click pans the page *and* dumps the clipboard into whatever is under
the cursor. GNOME cannot fix it either: Chromium subscribes to
`notify::gtk-enable-primary-paste` and pastes anyway with that key already
`false`. `middleClickPasteAllowed` is a Blink setting (`settings.json5`,
initial `true`) and `--blink-settings=` reads that exact table. It is per-app, so
the terminal keeps its middle-click paste, which is what you want there.

Watch out: Chromium ignores an unknown `--blink-settings` key **silently**, with
no message even at ERROR level (checked with a deliberately bogus key). A typo
here fails quietly — check names against `settings.json5`, not against the
absence of an error.

**Electron is Chromium**, so one list covers the browser and every Electron app.
Adding a future Electron app is one line — `chromium = true;` on its entry in
`desktopApps` (Nix-installed) or an entry in `systemChromiumApps` (apt).

Both spellings are there on purpose, and neither came from a support page:

- `MiddelButtonClickAutoscroll` is **Brave's**, typo and all. Enabling
  `brave://flags#middle-button-autoscroll` in a throwaway profile and reading
  what Brave then handed its own child processes is what settled it:
  ```bash
  brave-browser --user-data-dir=/tmp/probe &
  tr '\0' '\n' < /proc/<a-renderer-pid>/cmdline | grep enable-features
  #   --enable-features=MiddelButtonClickAutoscroll
  ```
- `MiddleClickAutoscroll` is **upstream Chromium/Electron's**, found in Electron
  binaries that contain no trace of Brave's spelling
  (`strings /usr/lib/claude-desktop/claude-desktop`).

An unrecognised feature name is ignored rather than rejected, so the pair is safe
everywhere and survives Brave fixing its typo.

`--enable-features` is used because that is what Brave's own flag entry injects,
and it demonstrably works for Electron too. The `--enable-blink-features` form
most guides give would very likely work as well — `MiddleClickAutoscroll` is a
Blink runtime-enabled feature:

```json5
// This is enabled by default on Windows only. The only part that's
// "experimental" is the support on other platforms.
{ name: "MiddleClickAutoscroll", status: "test" },   // runtime_enabled_features.json5
```

That comment is also the clearest statement of what this whole section is
working around: upstream considers autoscroll a Windows feature, and everything
else is opt-in.

#### The caret moves too, and that part is not fixable

In an **editable** area a middle click also drags the text caret to the click
point. There is no switch for it, and it is worth knowing why, because it looks
like something `middleClickPasteAllowed` should have covered.

Blink places the caret in `SelectionController::HandleMousePressEvent`, which
`MouseEventManager` calls for **every** button with no gate — it collapses the
selection at the hit-test position. `middleClickPasteAllowed` only suppresses the
paste that follows on mouse-up; the caret has already moved, deliberately:

```cpp
// Ignore handled, since we want to paste to where the caret was placed anyway.
handled = HandlePasteGlobalSelection(event.Event()) || handled;
```

And a page cannot work around it either. Autoscroll starts in
`Node::DefaultEventHandler`, i.e. as the mousedown's **default action** — the
same thing the caret placement is downstream of — so `preventDefault()` on middle
mousedown throws away the scrolling along with the caret. They are one behaviour.

So in a text editor it is autoscroll-with-a-moving-caret, or neither. To choose
neither for one app, drop the switch for it:

```nix
chromiumFlagsExclude = [ "--enable-features" ];   # no autoscroll, caret stays put
```

#### When an app rejects a switch

Not every Electron app forwards what it does not recognise. Most hand argv
straight to Chromium, but one that parses its own can **refuse to start**.
Joplin (installed here until 2026-09) ended its parser with

```js
if (arg.length && arg[0] === "-") throw new Error(_("Unknown flag: %s", arg))
```

having allowlisted specific Chromium switches by name — `--enable-features=` is
on that list, which is why autoscroll works there; `--blink-settings=` is not, so
it put up a modal *"An error occurred: Unknown flag"* instead of a window.
(Joplin is unusual this way: its desktop app shares CLI parsing with joplin-cli.)
Nothing installed today needs the exclusion; the mechanism stays for the next
such app.

An app drops individual switches with `chromiumFlagsExclude`, matched by prefix:

```nix
chromiumFlagsExclude = [ "--blink-settings" ];   # Joplin keeps autoscroll, keeps paste
```

Excluding one costs only what that switch bought, which beats the app not
opening. **There is no cheap way to test for this**: the failure is a GUI dialog,
so the app keeps running and prints nothing to stdout or stderr — launching it
and grepping the output finds nothing even when it is broken. If an app ever
shows that dialog, add one line to its entry.

A switch reaches a Chromium process **only** through the command line that
started it — no config file, no policy key, no environment variable. So every
launch path has to carry it, or the setting holds in some windows and not others:

| launch path | where the switches come from |
| --- | --- |
| a Nix app's own launcher | `patchDesktop`, for `chromium = true` apps |
| an apt app's own launcher | `chromium_flag_overrides` in `apps-setup` |
| web app launchers (Notion, YouTube Music) | `webAppEntry` |
| `$BROWSER` | `browserOpener` |
| a terminal `brave-browser` | not covered — nothing owns that argv |

The apt case is the interesting one: the `.deb` owns
`/usr/share/applications/brave-browser.desktop`, so `apps-setup` writes an
override of the same id into `~/.local/share/applications`, which XDG resolves
first. It is **regenerated from the system entry on every `make home`**, not
frozen as a copy — that is why an upgrade that adds a launcher action shows up
instead of being masked by a stale override, the failure mode of hand-copying a
`.desktop` file once. *Every* `Exec=` is rewritten, not just the first: Brave's
*New Window* and *New Incognito Window*, and VS Code's *New Empty Window*, are
separate desktop actions with their own.

Each generated override carries a marker comment on line 1 (legal before the
first group — checked with `desktop-file-validate`) holding two things:

```
# dome: generated [modules.apps.chromiumFlags:b133ee672d61] — edits are overwritten by `make home`.
#                  ^ whose file this is              ^ hash of (system entry + flags)
```

The **id** lets the sweep tell its own files from a launcher you wrote by hand,
so an app you later uninstall, drop from the list, or set `chromiumFlags = [ ];`
for does not leave a dead entry in the app grid.

The **stamp** is what makes it safe for another module to own the same `Exec`
line afterwards. `modules/gaming.nix` legitimately prepends `gamemoderun` to
CurseForge's, running after this by design. Comparing file *content* would see
"different" on every switch, rewrite the file and drop `gamemoderun` until
gaming.nix's activation put it back — and `apps-setup` run on its own (it is on
`PATH`) would drop it with nothing to restore it. Comparing the stamp asks the
question that actually matters instead: *have the source entry or the flag list
changed since this was generated?* If not, the file is left alone, whatever has
since been layered onto it.

Apps must be **fully quit** to pick up a switch change; `brave://version` shows
the command line actually in force.

#### Gecko: `system/77-gecko-policy.sh`

Firefox and Thunderbird take a preference, not a switch, and it goes in a policy
file for the same reason Brave's settings do — `prefs.js` is live state the app
rewrites on exit. `general.autoScroll` is one of the few preferences Gecko names
individually in its policy allowlist, so this works at all.

The `/etc` path is real but conditional, and was verified rather than assumed —
the lookup lives in JavaScript inside `omni.ja`, so `strings libxul.so` shows
nothing:

```bash
unzip -p <install>/omni.ja modules/EnterprisePoliciesParent.sys.mjs |
  sed -n '/_getConfigurationFile/,/^  }/p'
#   if (platform == "linux" && AppConstants.MOZ_SYSTEM_POLICIES) { SysConfD/policies/... }
unzip -p <install>/omni.ja modules/AppConstants.sys.mjs | grep -o 'MOZ_SYSTEM_POLICIES: *[a-z]*'
#   MOZ_SYSTEM_POLICIES: true      (Firefox snap AND nixpkgs Thunderbird)
```

That path is checked **first and returns immediately**, which is why it reaches
inside the Firefox snap (whose own tree is read-only, and whose AppArmor profile
already grants `/etc/firefox{,/,/**} rk`).

"Returns immediately" is also the trap: the system file **replaces** a shipped
`distribution/policies.json`, it does not merge with it. nixpkgs' Thunderbird
ships one containing `DisableAppUpdate`, so the policy written here carries that
key too — without it, installing this would quietly re-enable Thunderbird's
self-updater for a copy living in a read-only Nix store. The script also compares
its own keys against whatever the installed app ships and **warns** if it would
shadow one it does not carry, so that cannot go unnoticed if nixpkgs adds
another.

`geckoPolicy = false;` removes both files. Verify at `about:policies`.

#### Ghostty: not possible, and why

The terminal is the one app that cannot join in. Ghostty 1.3.1 has no autoscroll
and no way to express one — checked three ways rather than inferred from the
docs:

```bash
strings $(readlink -f $(which ghostty)) | grep -i autoscroll   # nothing
ghostty +list-actions | grep -iE 'scroll|pan|drag'             # only keyboard scroll actions
ghostty +validate-config --config-file=<(echo 'keybind = mouse_middle=scroll_page_down')
#   keybind: unknown error error.InvalidFormat                 # triggers are keyboard-only
```

So there is no config to set and nothing to bind a mouse button to. Scrolling
there stays `shift+page_up`/`shift+page_down` (plus `shift+home`/`shift+end`) and
the scrollbar. Ghostty also handles its own middle-click paste — it never reads
`gtk-enable-primary-paste` — so the Chromium switch above leaves the terminal's
paste alone, which is the behaviour you want in a shell anyway.

### Middle click never pastes

There is no single switch for this. Middle-click paste is the X11/Wayland
PRIMARY selection, and **every toolkit implements it separately** — so "turn it
off everywhere" is four settings, one per rendering stack, and an app is only
covered by the one that draws its text box:

| Stack | Where it is set | Covers |
|---|---|---|
| GTK 3/4 | `gtk-enable-primary-paste` dconf key, `modules/desktop-shell.nix` | Nautilus, Text Editor, Settings, GTK file dialogs, and the GTK chrome of Firefox |
| Blink | `--blink-settings=middleClickPasteAllowed=false` in `modules.apps.chromiumFlags` | Brave and every Electron app |
| Gecko | `middlemouse.paste`, `modules/apps.nix` | Firefox page content |
| Ghostty | *not possible* — see below | — |

The GTK key is **set explicitly rather than trusted**, because its default is not
the same everywhere and `gsettings get` in a Nix shell will lie to you about it:
nixpkgs' `gsettings-desktop-schemas` defaults it to `false`, Ubuntu's
`/usr/share/glib-2.0/schemas` defaults it to **`true`**, and which one an app
sees depends on the `XDG_DATA_DIRS` it was launched with. An app started from the
GNOME shell resolves Ubuntu's copy and pastes. A dconf value outranks every
schema default, which is what makes the answer the same for all of them.

**Gecko cannot be done with the policy in `system/77-gecko-policy.sh`,** which is
the trap worth knowing about, because that file already sets a mouse pref
(`general.autoScroll`) and adding one more next to it looks obvious. Gecko's
`Preferences` policy only accepts prefs matching an allowlist compiled into the
app — `allowedPrefixes` in `modules/policies/Policies.sys.mjs`, readable out of
the shipped `omni.ja`:

```
accessibility. app.update. browser. calendar. chat. datareporting.policy. dom.
extensions. general.autoScroll general.smoothScroll geo. gfx. intl. layers.
layout. mail. mailnews. media. network. pdfjs. places. print. signon.
spellchecker. ui. widget.
```

`middlemouse.` is not on it. Note `general.autoScroll` is there **by name**,
which is exactly why the autoscroll policy works and why this one cannot join
it — a `middlemouse` pref in `policies.json` is dropped with *"Preference not
allowed for stability reasons"* and silently does nothing.

Firefox is the Ubuntu snap, a read-only image, so autoconfig, the other route
for an arbitrary pref, is the packager's to set. The one that works whatever the
packaging is a per-profile `user.js`, which a home-manager activation step
writes into each Firefox profile it finds. Each line carries a
`// dome:no-middle-click-paste` marker, so the block comes out with one
`grep -v` and hand-written prefs stay. A profile made later is covered at the
next `make home`. A Gecko app built from nixpkgs could use autoconfig instead:
its wrapper ships `defaults/pref/autoconfig.js`, and `extraPrefs` appends to it.

Changes land at Firefox's **next start**, when Gecko reads the file.

**The terminal is the one place this is not possible.** Ghostty handles middle
click itself and never reads `gtk-enable-primary-paste`, it exposes no setting
for it, and its keybind triggers are keyboard-only
(`keybind = mouse_middle=...` → `error.InvalidFormat`), so there is nothing to
set and nothing to bind. Middle-click paste stays in Ghostty.

### Rice

`modules/rice/` is where this repo's own look goes: colours, fonts, icons,
wallpaper and the shell's styling. Nothing is picked yet. It sits behind
`modules.rice.enable`, which `hosts/zenbook-duo` turns on. Its
[README](modules/rice/README.md) has the rules (GNOME stays, extensions must
support GNOME 46, nothing that drains the battery) and where to look for ideas.

### Trading

`modules/trading/` installs MotiveWave from its Linux `.deb`, with no root step,
and `mw-studies`, which builds your own studies with JDK 25 and loads them into
a running MotiveWave. It sits behind `modules.trading.enable`, which
`hosts/zenbook-duo` turns on. Its [README](modules/trading/README.md) has the
steps.

### Camera

`system/81-camera.sh` installs GNOME Snapshot, which shows up as **Camera**.
Ubuntu 24.04's desktop comes with no camera app. Snapshot takes photos and
videos, and it is Ubuntu's own build (`gnome-snapshot`), so it matches the
desktop's GNOME 46. It needs no switch and skips by itself where there is no
GNOME desktop.

A laptop with a Windows Hello camera lists it as a second camera, with a dark
grey picture. Switch cameras in the app to get the normal one.

### HyperFrames Studio

`system/74-hyperframes.sh` installs
[HyperFrames Studio](https://github.com/heygen-com/hyperframes), HeyGen's app
for making videos out of HTML with an agent, from the vendor's own `.deb`.
nixpkgs does not have it.

- **What it installs:** the build that `latest.json` on the vendor's download
  host names, checked against the sha256 listed there. The `.deb` brings its own
  launcher, icon and AppArmor profile.
- **Updates:** the app updates itself. It reads the same `latest.json` and asks
  for your password to install the new `.deb`. `sudo make system` also upgrades
  it, and downloads only when the installed build is older.
- **Size:** a 172 MB download, about 650 MB installed.

### OpenWhispr

`system/76-openwhispr.sh` installs
[OpenWhispr](https://github.com/OpenWhispr/openwhispr) — voice-to-text dictation
with local Whisper/Parakeet models — from the vendor's GitHub release, exactly
as their Linux docs prescribe (`apt install ./OpenWhispr-*.deb`, so the
`ydotool` and `libpipewire` dependencies resolve; `dpkg -i` would not).

It is in the root layer rather than `modules/apps.nix` because nixpkgs does not
have it (checked) and the vendor ships a `.deb` — which installs its own
`/usr/share/applications` entry, so it needs none of the desktop patching the
Nix apps require. It is **not pinned to the dash**: it is hotkey-driven.

Two details worth knowing:

- **It is a ~1 GB install** (a 433 MB `.deb`, `Installed-Size` ≈ 985 MB). The
  script checks free space twice — once before spending the download, once
  against the real `Installed-Size` before unpacking — and declines with a
  message rather than filling `/`.
- **Every run costs a few hundred bytes, not 433 MB.** electron-builder
  publishes `latest-linux.yml` beside the binaries; the script reads the version
  and sha512 out of it, compares with `dpkg --compare-versions`, and downloads
  only when something newer exists. That checksum is also verified before
  installing.

Their docs also list a paste helper as a post-install step — `xdotool` for X11,
`wtype` for Wayland — so both are installed. Without one, dictation silently
pastes nothing.

The launchers adapt on their own: the Wayland `app_id` prefix is the basename
of the binary Chromium was *started* as, so it derives from `browserBin` rather
than being hardcoded — `brave-www.notion.so__-Default` under nixpkgs,
`brave-browser-www.notion.so__-Default` under the .deb.

Order matters when switching an existing machine over. The system layer must
install Brave *before* home-manager drops the Nix copy:

```bash
sudo make system   # installs Brave from the apt repo
make home          # drops the Nix copy, repoints the web apps
```

`./install.sh` already runs the two in that order.

One caveat on the key pin. Anthropic documents Claude Desktop's fingerprint, so
`75-claude-desktop.sh` verifies against a published value. Brave publishes no
machine-readable fingerprint for its apt keyring — `brave.com/linux` points at
`brave.com/signing-keys`, whose static HTML contains none of the three keys the
keyring actually ships (checked). `78-brave.sh` therefore pins the fingerprint
*set* it observed, cross-checked against the signature on the live
`dists/stable/InRelease`. That is trust-on-first-use: it cannot prove the first
fetch was honest, but it turns any later key swap into a loud failure rather
than silent trust for every future upgrade.

### A hand-installed Electron app that will not start

Symptom: an app extracted into `~/Applications` and given a launcher with
`mkdesktop` does nothing at all when clicked in the dash — no window, no error,
no crash dialog. From a terminal the same binary starts perfectly, which makes
it look like a launcher problem. It is not. Ask the journal:

```bash
journalctl --user -b | grep -iE 'FATAL|sandbox'
```

```
FATAL:sandbox/linux/suid/client/setuid_sandbox_host.cc:166] The SUID sandbox
helper binary was found, but is not configured correctly. … you need to make
sure that …/chrome-sandbox is owned by root and has mode 4755.
```

**Why the terminal lies.** On Ubuntu 24.04 `kernel.apparmor_restrict_unprivileged_userns=1`
means a process whose AppArmor profile lacks `userns` cannot create the user
namespace Chromium's sandbox needs; it is transitioned into the restrictive
`unprivileged_userns` profile and denied `CAP_SYS_ADMIN`. Chromium then tries the
setuid helper, which a tarball unpacked as your own user can never satisfy, and
aborts rather than run unsandboxed. **Confinement is inherited across `exec`**,
and this repo's shell is a Nix binary already covered by `nix-store-userns` — so
an app launched from that terminal inherits the `userns` grant and works, while
the same app launched by gnome-shell (unconfined) does not. The kernel says so
outright:

```bash
journalctl -b | grep -i userns   # → "Userns create - transitioning profile" then DENIED sys_admin
```

**The fix** is `system/85-apparmor-userns.sh`, which installs
`/etc/apparmor.d/home-apps-userns` — unconfined apart from granting `userns` to
`@{HOME}/Applications/**`, modelled on Ubuntu's own `/etc/apparmor.d/brave`.
Applied by `sudo make system`; the app must be **fully quit** and reopened
afterwards. Note that a still-running copy makes a dash click merely focus the
existing window, which looks like success either way.

Deliberately *not* the two obvious shortcuts. `--no-sandbox` answers a
sandboxing restriction by removing the sandbox. `chmod 4755` on the helper puts
a setuid-root binary inside a directory its owner can rewrite at will, and is
undone by the next time the app is re-extracted.

The scope is stated plainly in the profile: the attachment is a glob over the
whole directory rather than a list of known apps, so an Electron app added later
needs no repo change — but `~/Applications` is user-writable, so anything put
there gains unprivileged userns too. That remains far narrower than turning the
sysctl off, which would hand it back to every binary on the machine including
anything downloaded to `/tmp`. To tighten it, name the binaries explicitly in
place of the `**`.

### A hand-installed Qt (Qt Creator) that will not start

Symptom, from Qt Creator installed by the Qt online installer into `/opt/Qt`:

```
qt.qpa.plugin: From 6.5.0, xcb-cursor0 or libxcb-cursor0 is needed to load the
  Qt xcb platform plugin.
Could not load the Qt platform plugin "xcb" in "" even though it was found.
This application failed to start because no Qt platform plugin could be
  initialized. Reinstalling the application may fix this problem.
```

"even though it was found" is the confusing part, and the one thing the message
suggests — reinstalling — cannot help. The plugin file is present and intact; it
links against a library Ubuntu does not install by default. Ask the plugin
directly rather than the app:

```bash
ldd /opt/Qt/Tools/QtCreator/lib/Qt/plugins/platforms/libqxcb.so | grep 'not found'
#   libxcb-cursor.so.0 => not found
```

Qt 6.5 added a hard dependency on libxcb-cursor for X11 cursor themes. The Qt
installer neither bundles it nor checks for it — it has no package manager to
ask, which is the gap `system/83-qt-runtime.sh` fills. It needs no switch: it
detects a hand-installed Qt (`/opt/Qt`, `~/Qt`, or `qtcreator` on `PATH`),
installs `libxcb-cursor0`, and does nothing at all on a machine without one.

```bash
sudo make system     # or: sudo bash system/83-qt-runtime.sh
```

**Why it happens on a Wayland machine at all**, given Qt ships a working wayland
plugin — Qt refuses to use it under GNOME:

```
Warning: Ignoring WAYLAND_DISPLAY on Gnome. Use QT_QPA_PLATFORM=wayland to run
         on Wayland anyway.
```

So Qt apps here run on XWayland through xcb, and xcb is the plugin with the
missing library. `QT_QPA_PLATFORM=wayland` does start the app (that is how
`qtcreator -version` was got out of it before the fix) and scales more crisply
on a HiDPI panel, but avoiding that path on GNOME is Qt's own decision, so
nothing here overrides it for every Qt app on the machine. Set it per-launch if
you want it.

`libxcb-xinerama0` is the package every answer online adds alongside. It is
deliberately **not** installed: nothing in this Qt references that soname
(`objdump -p` over the shipped `.so` files finds no `libxcb-xinerama` at all),
and `libqxcb.so` has exactly one unresolved library.

**The generic-cog icon is a separate problem, and `mkdesktop` is the wrong tool
for it** — this is the one hand-installed app that does *not* want one, and
reaching for it puts a third Qt Creator in the app grid.

The installer really does write launchers. Run as root it puts them in
**`/usr/local/share/applications`** (`org.qt-project.qtcreator.desktop`,
`Qt-MaintenanceTool.desktop`), which is on `XDG_DATA_DIRS` — so they are found,
they launch, and they carry the right `MimeType`, `%F` and `StartupWMClass`.
Only one line is wrong:

```ini
Icon=QtProject-qtcreator     # Qt Creator
Icon=QtIcon                  # Qt Maintenance Tool
```

Those are icon **theme names**, looked up in the icon search path. The installer
even creates the entire directory layout to hold them —
`/usr/local/share/icons/hicolor/{16x16,…,512x512}/apps` — and then never copies
the icons in. Eight directories, zero files:

```bash
find /usr/local/share/icons -type f | wc -l    # 0
```

So the entry works perfectly and shows a grey cog forever, which reads like a
broken launcher when nothing about it is broken. `system/83-qt-runtime.sh`
copies Qt's own icons into the tree Qt made for them (and installs
`/opt/Qt/icons/QtIcon.png` for the Maintenance Tool, which ships outside any
hicolor layout). One launcher, with its icon.

Writing an `mkdesktop` entry instead — absolute `Exec`, absolute `Icon` — also
produces a working launcher, but a launcher with a *different desktop id*, so
GNOME shows it **alongside** the vendor's rather than instead of it. That is
where the third icon comes from. Before running `mkdesktop` on anything, check
whether the vendor already installed an entry, and check `/usr/local/share` —
not just `/usr/share` and `~/.local/share`:

```bash
grep -rl "$(basename /opt/Qt/Tools/QtCreator/bin/qtcreator)" \
  /usr/share/applications /usr/local/share/applications ~/.local/share/applications
```

The same script also takes `/usr/local/share/{applications,icons}` back from
mode **0777**, which the installer leaves them at. A world-writable directory
that GNOME reads `.desktop` files out of lets any local process drop in a
launcher every user of the machine sees and may click.

### Reinstalling this machine

Most of a rebuild is already free: the repo is on GitHub and `./install.sh`
re-derives the rest. `migrate/` covers the narrow set of things it cannot —
what lives only on this disk.

```bash
make preflight-wipe DEST=/media/$USER/STICK   # read-only: what would be lost
make backup DEST=/media/$USER/STICK           # capture it, browsers closed
# … wipe, install, first boot …
bash /media/$USER/STICK/dome-backup/restore.sh
```

`--preflight-wipe` answers one question: *if this disk were erased in five
minutes, what would be gone that no clone could bring back?* Hard failures are
unrecoverable-after-the-fact (unpushed commits, a missing `user-config.nix`, a
destination on the disk being erased); warnings merely cost time. What it cannot
know — whether your only TOTP seed lives here — it names instead of pretending
to check.

`backup.sh` captures seven things git cannot: `~/.ssh` and `~/.gnupg`, the
gitignored `user-config.nix`, the login keyring, the browser profiles, the OBS
scene collections and profiles, the vault (still encrypted), and
**`/etc/NetworkManager/system-connections`**. That last one is easy to forget
and the most annoying to lose: it is root-owned, so a `$HOME` backup misses it,
and without it you cannot get online on the fresh install to fetch anything
else. It needs sudo; if sudo is unavailable the script says plainly that WiFi
was not captured rather than failing silently.

Three refusals, all for the same reason — a backup you cannot restore is worse
than none, because you will not find out until it matters:

- a destination on the same physical disk as `/`
- Brave or Firefox running (their profiles are live SQLite; copying one open
  yields a profile that looks fine and is corrupt)
- any archive that does not read back after being written

**`restore.sh` is copied onto the media by `backup.sh`.** That is deliberate,
not duplication. The restore happens on a fresh install *before* the repo has
been cloned — you need the SSH key to clone over SSH — so a restore tool that
lived only in the repo could never run when it is needed. Splitting
`user-config.nix` into its own archive is part of the same bootstrap: it means
the home restore never creates `~/.dotfiles`, which would make `git clone`
refuse a non-empty directory.

Each restore phase is idempotent and logs why it is skipping, so re-running
after installing a missing app picks up what could not apply the first time —
Firefox's profile needs `~/snap/firefox` to exist, so `restore.sh --only
firefox` after the first launch finishes the job.

### Disk encryption (LUKS)

Nothing in dome can encrypt a disk. LUKS has to be created while the disk is
being partitioned — Ubuntu installer → **Advanced features… → Use LVM and
encryption** — and a running root filesystem cannot be retrofitted safely. What
dome does is close the two gaps the installer leaves behind.

**The passphrase is unrecoverable.** This is the part that catches people
arriving from Windows. BitLocker generates a recovery key *for* you and escrows
it to your Microsoft account, so you can look it up later. LUKS has no
equivalent: you choose the passphrase, it is never displayed again, and it
cannot be extracted from the disk — the master key is stored wrapped by an
Argon2id derivation of it, which is one-way. Forget it and the data is gone.
There is no support line and no backdoor.

So `./setup.sh` refuses to be quiet about it. When it detects that `/` sits on
dm-crypt (it walks the chain upward, so it still sees LUKS through LVM) it shows
a full-screen warning and then asks where to keep a header backup, storing the
answer as `luksHeaderBackupDir` in `user-config.nix`. On an unencrypted machine
— WSL, Codespaces, a generic box — it asks nothing.

`system/95-luks.sh` then runs last in the system layer, so its warning is still
on screen when the run ends. It is read-only unless `luksHeaderBackupDir` is
set, and never fails the run:

- **Single-keyslot volumes.** The installer enrols exactly one passphrase and
  stops. The script counts enabled keyslots (LUKS1 and LUKS2 dump formats
  differ) and, if there is only one, prints the `cryptsetup luksAddKey` command
  for the specific device. Put a long random string in that second slot and keep
  it in a password manager — that is your recovery key.
- **Header backups.** The LUKS header holds the wrapped master key in the first
  few MB of the partition. Corrupt it and the *correct* passphrase stops
  working. The script writes `luks-header-<uuid>.img`, `chmod 600`, and verifies
  it reads back as a valid header.

Two refusals worth knowing. It will not write the backup to the same physical
disk the header protects — you could never mount the filesystem holding it
without the header you are trying to recover — and it will not silently
overwrite an existing backup, because that file is a *snapshot* of the keyslots:
after a passphrase change the old file still opens the disk with the old
passphrase. Delete and re-take it when you change one.

The destination is read from `user-config.nix` rather than an environment
variable for the reason `lib.sh` documents: `sudo`'s `env_reset` would drop a
`LUKS_BACKUP_DIR=…` prefix, and a backup that silently never happens is worse
than none.

**On the Duo specifically:** the passphrase prompt runs in the initramfs, which
has no Bluetooth stack and no on-screen keyboard. The keyboard must be
physically attached at boot — detached, it is a Bluetooth device and you cannot
type the passphrase at all. Worth proving to yourself on the first boot rather
than discovering it later.

### Skipping the passphrase with the TPM (opt-in)

`system/96-tpm-unlock.sh` can enrol the encrypted root into the TPM so the disk
unlocks from the chip and no passphrase is typed at boot. It is **off by
default** and gated on `tpmAutoUnlock = true` in `user-config.nix`, because it is
a genuine trade-off: the disk stays encrypted against a pulled drive, but anyone
who can power the machine on reaches the login screen without the disk
passphrase. It does not hold against someone who has the whole laptop either.
PCR 7 only checks Secure Boot, and the initramfs in `/boot` is not encrypted or
checked, so they can change it and the TPM hands the key to their copy.
`tpmStrictBoot = true` closes that: the key is also sealed to PCRs 8 and 9,
where GRUB records the boot command line and every file it loads. The cost is
one passphrase boot after each kernel update, then
`sudo clevis luks regen -d <device> -s <slot>` to seal it to the new boot. The
passphrase keyslot is never removed, so it remains the automatic fallback.

It uses **Clevis**, not `systemd-cryptenroll`. The systemd-native
`tpm2-device=auto` option is honoured only by `sd-cryptsetup`, which is not in
Ubuntu's `initramfs-tools` initramfs (Launchpad #1980018) — on stock Noble the
option is silently ignored and the disk still prompts. Getting it would mean
replacing `initramfs-tools` with dracut, a large change to the boot pipeline the
rest of this repo assumes; Clevis plugs into the initramfs Ubuntu already ships,
so `/etc/crypttab` is left untouched. The script installs the Clevis packages, a
small `tss-user` initramfs hook (24.04's `clevis-initramfs` omits the `tss` user
the TPM tooling drops to — without it the unseal fails and boot falls back to the
prompt), binds the volume to **PCR 7**, rebuilds the initramfs, and verifies the
result before you ever reboot.

PCR 7 measures Secure Boot state, so the binding survives ordinary signed kernel
and initramfs updates but re-locks after a Secure Boot or firmware-key change (a
BIOS `dbx` update, a MOK enrolment, or turning Secure Boot off). When that
happens you simply get the passphrase prompt again — expected and safe — and
re-enrol to capture the new state. The script prints the exact `clevis luks
unbind`/`bind` commands for both re-enrolling and turning it off. The enrol step
needs your existing passphrase, so on a non-interactive run it prints the one
command to run rather than failing.

### Logging in without pressing Enter (opt-in)

`loginPinLength = 4;` in `user-config.nix` makes the login screen and the lock
screen submit the password by themselves the moment it reaches that many
characters — a Windows Hello PIN, on GNOME. `0` (the default) leaves both
screens asking for Enter. `loginRateLimit = true;` is the lockout that makes a
short PIN defensible; the two are separate switches and either works alone.
`sudo`, polkit's admin prompts and the text consoles get a lockout of their own:
10 failures lock them for 10 minutes. It is counted apart from the login screen,
so one never locks the other, and a locked login screen can still be reset with
`sudo faillock --user $USER --reset`. That stops guessing at those prompts. It
does not stop a program already running as you. Your PIN also locks your login
keyring, a file in `~/.local/share/keyrings` that the program can read and test
PINs against, and `/usr/sbin/unix_chkpwd` checks your password with no count at
all. Once it has the PIN, `sudo` takes it on the first try. A longer password
is what protects against that.

**It does not check the password after every character, and neither does Windows.**
A Hello PIN is a fixed-length credential and Windows submits at that length. Per-
character checking is not merely slow here, it is impossible, and gnome-shell's
own `gdm/authPrompt.js` says so in three places: every check is a full PAM
conversation and `pam_unix` on Ubuntu has no `nodelay`, so a wrong answer costs
~2 s; `_onVerificationFailed()` calls `clear()`, which does `_entry.set_text('')`,
so the box is **wiped** after every wrong answer; and `_activateNext()` calls
`updateSensitivity(false)`, which drops the entry's `reactive` and moves key
focus away until the answer comes back. Character 1 would be erased before
character 2 could be typed.

So `system/gnome-extensions/pin-unlock@dome.local` submits at a known length
instead. It hooks nothing private: `authPrompt.js` wires the entry up with
`entry.clutter_text.connect('activate', …)`, so emitting `activate` on that
`ClutterText` *is* pressing Enter, and the entry is found through the stage's key
focus rather than by importing the dialog — the same code covers both screens and
a shell that rearranges either one quietly stops matching instead of breaking.

The extension is installed to `/usr/share/gnome-shell/extensions`, not into
`~/.local/share`, because **the login screen is not your session**: it is
gnome-shell running as the `gdm` user, which cannot read anything under `/home`.
One system-wide copy serves both screens. Enabling it is per-user and therefore
happens twice — `system/87-login-pin.sh` writes the greeter's dconf drop-in and
re-runs Ubuntu's own `/usr/share/gdm/generate-config`, and
`modules/desktop-shell.nix` adds the uuid to `enabled-extensions` for the lock
screen (that list is authoritative, so an extension merely switched on in the
Extensions app is switched back off at the next `make home`).

**If the length is wrong you are not locked out.** A `loginPinLength` shorter
than the real password would otherwise submit a prefix forever with no way to
finish typing, so the extension disarms after 3 auto-submits and the prompt falls
back to type-it-and-press-Enter. The counter resets whenever the auth screen is
re-entered, so a correct PIN always rearms it.

Two things it genuinely costs. Auto-submitting at a known length **tells anyone
holding the machine how long your password is** — they can type characters until
it submits itself. And a typo becomes a failed attempt with no Enter pressed. It
does not otherwise weaken anything: guessing was already unlimited, and Enter is
not a speed bump to an attacker with a script.

`metadata.json` declares `shell-version: ["46"]` only. A different GNOME lists it
as outdated and does not load it, which is the safe direction; the script says so
out loud rather than leaving a feature that silently does nothing.

### Rate-limiting password guesses (opt-in)

Ubuntu ships **no lockout at all**. `pam_faillock` is installed and
`/etc/security/faillock.conf` exists with every line commented out, but nothing
in `/etc/pam.d` references the module — so guessing is unlimited, at the ~30
tries a minute `pam_unix`'s failure delay allows. A 4-digit PIN is 10,000
combinations, i.e. under six hours. `loginRateLimit = true;` cuts that to 8 tries
per 15 minutes, or several days.

**It keeps two separate counts.** The usual advice is to put faillock in
`/etc/pam.d/common-auth`, which catches every service at once with one count.
That is wrong here: a lockout would then take the recovery tools with it, and
the only way back into the machine is a rescue boot. So:

- **The screens** (`gdm-password`): 8 failures lock them for 15 minutes.
- **Admin** (`sudo`, `sudo -i`, polkit's admin prompts and the text consoles):
  10 failures lock them for 10 minutes. Each `sudo` waits its own 2 seconds,
  so without a count, hundreds of guesses can run at once. In a 24.04
  container, 10 of 200 guesses started at once got through before the lock.
  This does not stop a program already running as you (see the section above).

One never locks the other, and both clear themselves, so a lockout is always
fixable from the machine itself:

```bash
sudo faillock --user "$USER" --reset                            # clear the screens now
faillock --user "$USER"                                         # the screens' tally
sudo faillock --dir /var/lib/faillock-admin --user "$USER"      # the admin tally
```

`system/88-faillock.sh` **replaces** `@include common-auth` in each of those
PAM files rather than wrapping it. faillock has to bracket the
module that checks the password — `preauth` before it, `authfail` after it to
count the failure, `authsucc` after that to clear the count — and common-auth
ends in `auth requisite pam_deny.so`, which aborts the stack the instant
authentication fails. An `authfail` line placed after the include is therefore
**unreachable, and no failure is ever counted**. The widely-copied Debian
faillock recipes have this bug: the stack looks right, logs nothing, and locks
nobody out. The block is common-auth's own module list with the three phases
woven through it, and the script refuses to touch anything — restoring the stock
`@include` — if `common-auth` ever stops being the list it was copied from
(`pam-auth-update` running for a new module, fingerprint login, a domain join).

`authsucc` is `optional`, not the customary `sufficient`: `sufficient` returns
success immediately and would skip the `auth optional pam_gnome_keyring.so` line
below it, so the login keyring would stop unlocking itself. The control flag only
decides how the result is combined; the counter is cleared either way.

Turning the switch off restores the byte-identical stock file, and a stock copy
is kept at `/var/backups/dome/gdm-password.orig` before the first change.

### No icon flashing in the dash on copy/paste

Claude Code checks the clipboard on every paste to see whether you pasted an
image. On Wayland it reaches for `wl-clipboard`, and that used to make an icon
blink in the dash on every copy and paste.

GNOME 46 does not implement `wlr-data-control`, so `wl-paste`/`wl-copy` have no
headless way to read the clipboard. They map a real (1x1) toplevel purely to
receive a keyboard-focus serial — visible in `WAYLAND_DEBUG=1 wl-paste`:

```
-> xdg_toplevel@15.set_title("wl-clipboard")
-> wl_surface@13.attach(wl_buffer@18, 0, 0)   # mapped, so the dash draws it
   wl_keyboard@12.enter(...)                  # the serial it was after
-> xdg_toplevel@15.destroy()                  # ~20ms later
```

It never calls `set_app_id`, so the shell cannot match it to a `.desktop` and
draws a generic placeholder — the flash. `xclip` does the same job through
Xwayland with a window it never maps, so nothing is drawn.

`modules/ai.nix` therefore installs `xclip` and puts tiny `wl-paste`/`wl-copy`
shims in front of **Claude Code only**, via a `claude` shell function. They are
deliberately not installed into the profile: they cover just the flags Claude
Code passes, so they must not shadow the real `wl-clipboard` system-wide. With
no `DISPLAY` to borrow they hand back to the real tool — a brief window beats a
broken clipboard.

Installing `xclip` matters on its own: Ubuntu ships neither `xclip` nor
`wl-clipboard` by default (they arrive only as *Recommends* of packages like
`pass`), so without it Claude Code has no clipboard helper at all and pasting a
screenshot into it silently does nothing.

## Configuration

Your personal settings are stored in `user-config.nix` (git-ignored):

```nix
{
  name = "Your Name";
  email = "your@email.com";
  
  modules = {
    python = true;   # Enable Python tools
    node = true;     # Enable Node.js tools  
    java = false;    # Disable Java tools
    ai = true;       # Enable AI tools
  };
}
```

## Common Commands

```bash
# Version management
pyenv install 3.12.0    # Install Python version
pyenv global 3.12.0     # Set global Python
nodenv install 20.0.0   # Install Node version  
nodenv global 20.0.0    # Set global Node

# Update dotfiles
cd ~/.dotfiles && git pull
home-manager switch --flake path:.#generic -b backup   # or your host profile

# Update packages
nix flake update

# Tests and housekeeping
make test               # unit-test system/lib.sh and the vault (sudo make test covers the root paths)
make gc                 # delete Nix generations older than 30 days
```

Note the `path:.` — a plain `.` flake ref copies only git-*tracked* files, which
would silently skip your git-ignored `user-config.nix`.

`make test` runs `tests/test-lib.sh` against the helpers in `system/lib.sh` —
plain bash and coreutils, so it works on a fresh machine before Nix exists. It
exists because `shellcheck` and `nix eval` both pass happily on a script whose
*detection* helper returns the wrong answer, which is how a `| grep -q` pipeline
under `pipefail` came to silently disable a whole section of
`system/25-memory.sh`. See the note at the top of `CLAUDE.md`.

It then runs `tests/test-vault.sh`, which breaks each part of the vault on
purpose (a dead guard, a dead gocryptfs, a missed sleep, a corrupt settings
file) and checks the rest still holds. It uses a throwaway vault in a
throwaway home with its own D-Bus session, so your vault and settings are never
touched, and it skips on a machine without FUSE or the vault installed.

Nothing runs `nix-collect-garbage` automatically: every `make home` leaves the
previous generation behind and each one pins its whole closure, but deleting the
generation you were about to roll back to is not a surprise a provisioning run
should spring on you. `make gc` is the deliberate version.

## Updating & recovering

`make update` bumps the pinned inputs in `flake.lock` — nixpkgs, home-manager,
and therefore every `pkgs.*` package. The repo tracks `nixos-unstable`, which is
newest but occasionally ships a **mid-transition snapshot** (e.g. a glibc
mass-rebuild in progress) where core tools like `git` or `vscode` fail at runtime
with `GLIBC_ABI_* not found` errors.

If an update misbehaves, undo it with one command:

```bash
make rollback   # restore flake.lock to the committed pin and re-activate
```

`make rollback` reverts the lockfile and rebuilds via `nix run
home-manager/master`, which works **even when the bad update left the profile's
`git`/`home-manager` broken** (nix's own fetcher doesn't depend on those). It's
just `git restore flake.lock` + a re-activation — safe to run any time.

**Prefer stability over newest?** Point the flake at a stable release instead of
unstable. Claude (official installer) and Gemini (npm) stay on the latest either
way, so the only cost is slightly older system packages — no more mid-rebuild
breakage:

```nix
# flake.nix — use the current stable release (25.05 as of mid-2026)
nixpkgs.url      = "github:NixOS/nixpkgs/nixos-25.05";
home-manager.url = "github:nix-community/home-manager/release-25.05";
```

Then `nix flake update && make home` to re-lock onto the stable channel.

## Why This Setup?

- **Declarative**: Everything defined in code
- **Reproducible**: Same setup, everywhere
- **Modular**: Only install what you need
- **Cross-platform**: Works on any Linux/macOS
- **Version Control**: Your entire dev environment in git

## Structure

```
dome/
├── install.sh             # Full-machine setup (system layer + Nix + home-manager)
├── bootstrap.sh           # User-layer-only setup (Codespaces/WSL)
├── Makefile               # make system / home / doctor / update
├── user-config.nix        # Your settings (git-ignored, never committed)
├── user-config.template.nix # Template for user-config.nix
├── flake.nix              # Nix flake definition (host-profile outputs)
├── home.nix               # Main home-manager configuration
├── hosts/                 # Per-machine profiles (generic, zenbook-duo, ...)
├── modules/               # Development environments + machine modules
│   ├── python.nix         # Python + pyenv
│   ├── node.nix           # Node.js + nodenv
│   ├── java.nix           # Java development
│   ├── ai.nix             # AI tools (Claude Code, Codex, skills CLI, keybindings)
│   ├── terminal.nix       # Ghostty + default-terminal wiring (not under apps)
│   ├── rice/              # The desktop's own look, and its rules (README.md)
│   ├── trading/           # MotiveWave + mw-studies for custom studies (README.md)
│   ├── gaming.nix         # GameMode-wrapped game launchers (see system/86-)
│   ├── tinyproxy.nix      # Local HTTP/HTTPS proxy as a user service
│   ├── obs.nix            # OBS recording hotkeys that work unfocused
│   ├── vault.nix          # Encrypted ~/Vault that locks itself (+ vault.py, vault-*.sh)
│   └── cloud.nix          # gcloud (official)/Terraform/Pulumi/cloud CLIs/k8s
├── system/                # Idempotent root-layer scripts (Ubuntu)
│   └── gnome-extensions/  # Shell extensions the GDM greeter needs, so they
│                          # install to /usr/share, not to ~/.local/share
├── tests/                 # Tests for system/lib.sh and the vault (`make test`)
└── docs/                  # research archive
```

## Secrets policy

This is a public repository — treat it accordingly:

- `user-config.nix` (name, email, host, module choices) is **git-ignored**;
  only the neutral template is tracked, and CI fails if the real file ever
  becomes tracked.
- No keys, tokens, or passphrases belong anywhere in the tree. CI runs a
  gitleaks scan on every push/PR as a backstop.
- Future encrypted secrets (API tokens etc.) are planned via `sops-nix`
  (age-encrypted, safe to commit). Until then, keep
  secrets out entirely.

## Troubleshooting

**Nix not found after install:**
```bash
source ~/.nix-profile/etc/profile.d/nix.sh
```

**File conflicts during setup:**
```bash
home-manager switch --flake path:.#generic -b backup   # or your host profile
```

---

**License**: GPL-3.0 or later. Feel free to clone, fork, make it your own. If you
share a copy, changed or not, share it under the same licence, with its source.
I tried to make it easy to setup with just 1 script.

Copyright (C) 2025-2026 Jowi Aoun. The full text is in `LICENSE`.
