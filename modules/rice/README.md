# Rice

This folder holds the repo's own look for the desktop: colours, fonts, icons,
wallpaper and how the shell is styled. Nothing is picked yet. This page has the
rules, where the look lives today and where to look for ideas.

## Rules

1. **GNOME stays.** The Zenbook Duo support (`~/p/linux-on-zenbook-duo`) talks
   to GNOME's display code for the second screen, the touch mapping and the
   keyboard dock. Hyprland or any other compositor would break all three, so
   the rice dresses GNOME.
2. **GNOME 46 only.** Ubuntu 24.04 runs GNOME Shell 46.0, and GNOME itself is
   at 51. Most new extensions and shell themes start at 48. GNOME refuses to
   load an extension that does not list 46 (see the check below).
3. **Creative, but cheap to run.** This laptop is on battery about 5.8 h a day,
   on an Intel Arc iGPU. Read the costs below, and measure anything that moves
   before keeping it.
4. **New parts go here, behind `modules.rice.enable`.** One line in
   `hosts/zenbook-duo/default.nix` turns the whole rice off, and
   `make rollback` goes back one switch.
5. **Root parts go in `system/`.** The login screen, the boot splash and GRUB
   belong to root, so they need a script there, run by `sudo make system`.
6. **The app grid and the dash pins stay yours.** The rice never writes them
   (see `CLAUDE.md`).

## Adding an extension

The Nix builds follow the newest GNOME, so check each one lists 46 before using
it:

```bash
d=$(nix build --no-link --print-out-paths 'path:.#homeConfigurations.zenbook-duo.pkgs.gnomeExtensions.dash-to-panel')
jq '."shell-version"' "$d"/share/gnome-shell/extensions/*/metadata.json
```

Dash to Panel prints `["46", … "51"]`, so it loads. If 46 is missing, pin the
last version that lists it from the extension's page on extensions.gnome.org.

Install it the way `modules/desktop-shell.nix` does (its header says why), and
add its uuid to `modules.desktopShell.extraExtensions`. The enabled list is
pinned, so an extension turned on any other way is off again after `make home`.

## What costs what

About free once set:

- Colours, GTK and icon themes, cursors and fonts
- A still wallpaper, with a light and a dark version
- Terminal and prompt colours
- Static blur, which blurs the wallpaper once

Costs battery the whole time it is on:

- Animated or live wallpapers. The GPU redraws the screen even when nothing
  else changes
- Dynamic blur, which is worked out again on every frame behind moving windows
- Extensions that check something all the time, like a system monitor or
  weather in the panel

Window animations only cost while they play, so they are small.

To measure, unplug, leave the desktop idle for a few minutes, and read the
draw with and without the change:

```bash
upower -i /org/freedesktop/UPower/devices/battery_BAT0 | grep energy-rate
```

`top` shows how much CPU `gnome-shell` uses.

## Where the look lives today

| What | Where |
|------|-------|
| Dark mode, Yaru-dark GTK and icon theme (set once) | `modules/rice/default.nix` |
| Taskbar position, size and icon spacing | `modules/desktop-shell.nix` |
| Enabled extensions | `modules/desktop-shell.nix` |
| Ghostty padding, follows dark mode | `modules/terminal.nix` |
| Starship prompt | `home.nix`, `programs.starship` |
| VS Code: Tokyo Night, Fira Code | `home.nix`, `programs.vscode` |
| lazygit colours | `home.nix`, `programs.lazygit` |
| Volume click silenced through the sound theme | `home.nix`, `silenceVolumeBeep` |
| PIN on the lock and login screen | `system/87-login-pin.sh` |

Once there is a palette, these read their colours from here.

## Creative ideas that stay cheap

- **Light and dark wallpapers** that swap with the dark mode switch. GNOME has
  a key for each.
- **A wallpaper that changes with the time of day.** GNOME reads a slideshow
  file with set times, and only redraws when the picture changes.
- **The palette from one picture you love**: a painting, an album cover, a
  photo you took. Pick the colours once with Coolors. Nothing runs afterward.
- **A display font for the clock and panel**, and a plain one for the rest.
- **A matching boot splash and login screen.** You see them once per boot and
  they cost nothing after.
- **A sound theme.** The lookup that silences the volume click takes a whole
  set: login, notifications, errors.
- **A custom cursor.** Free, and few people change it.
- **A retro or pixel art look**, from a Lospec palette and a bitmap style font.

## Where to look for ideas

Whole setups:

- [r/unixporn](https://www.reddit.com/r/unixporn/): search `[GNOME]` for rices
  on the same desktop. Most posts list their extensions, themes and fonts in a
  comment
- [r/gnome](https://www.reddit.com/r/gnome/)
- [awesome-linux-ricing](https://github.com/avtzis/awesome-linux-ricing) and
  [awesome-ricing](https://github.com/fosslife/awesome-ricing): lists of themes
  and tools. The second one has not changed since June 2024

GNOME pieces:

- [extensions.gnome.org](https://extensions.gnome.org/): shell extensions
- [gnome-look.org](https://www.gnome-look.org/): GTK themes, shell themes,
  icons, cursors and wallpapers

Colours:

- [Catppuccin](https://catppuccin.com/) and [Rosé Pine](https://rosepinetheme.com/):
  palettes with versions for most apps
- [Tinted gallery](https://tinted-theming.github.io/tinted-gallery/): over 230
  colour schemes side by side
- [Lospec palette list](https://lospec.com/palette-list): small palettes made
  for pixel art, for something less common
- [Coolors](https://coolors.co/): build a palette by hand or from a picture
- [terminal.sexy](https://terminal.sexy/): try terminal colours in the browser

Already on this machine:

- `ghostty +list-themes`: about 800 terminal themes, with a preview
- `starship preset --list`: 12 prompt presets, shown at
  [starship.rs/presets](https://starship.rs/presets/)

Fonts:

- [Nerd Fonts](https://www.nerdfonts.com/): coding fonts with icons added,
  which Starship and panels use
- [Programming Fonts](https://www.programmingfonts.org/): try coding fonts side
  by side
- [Fontshare](https://www.fontshare.com/): free display fonts

Wallpapers:

- [Wallhaven](https://wallhaven.cc/)
