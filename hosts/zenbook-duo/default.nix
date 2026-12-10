# Host profile: the ASUS Zenbook Duo (2024) UX8406MA running Ubuntu 24.04.
# Pairs with the system layer: sudo make system HOST=zenbook-duo
#
# Nothing Duo-specific lives in this repo. The hardware support comes from
# github.com/JowiAoun/linux-on-zenbook-duo (flake input `zenbook-duo`), whose
# home-manager module generates the duo-* user units, the config file and the
# EasyEffects speaker chain; system/40-zenbook-duo.sh runs that repo's root
# installer (udev, sudoers, the helper, the touchpad quirk, GRUB).
{ config, inputs, ... }:

{
  imports = [ inputs.zenbook-duo.homeManagerModules.default ];

  # Nix-installed GUI apps get icons/.desktop/XDG integration on Ubuntu.
  targets.genericLinux.enable = true;

  # One Windows-style taskbar along the bottom instead of the left-hand dock
  # plus a separate top bar. Applies at the next login, not on switch.
  modules.desktopShell.enable = true;

  # This repo's own look. modules/rice/README.md has the rules.
  modules.rice.enable = true;

  # MotiveWave and the tools to write studies for it. modules/trading/README.md.
  modules.trading.enable = true;

  # yt-dlp signs in to YouTube with a throwaway account, kept in its own
  # Firefox profile so your real logins are never used. Open it with
  # `firefox -P yt-dlp --no-remote` to sign in.
  programs.yt-dlp.settings.cookies-from-browser =
    "firefox:${config.home.homeDirectory}/snap/firefox/common/.mozilla/firefox/yt-dlp";

  zenduo = {
    enable = true;
    # Run the daemons from the live checkout rather than the flake's package,
    # so an edit there is live after `systemctl --user restart duo-*`. The
    # system layer clones the repo to this path if it is missing (override
    # with ZENDUO_REPO for `make system`; keep the two in step).
    repoPath = "${config.home.homeDirectory}/p/linux-on-zenbook-duo";
    # watchBacklight / watchRotation stay off until each passes the graduation
    # protocol (linux-on-zenbook-duo/docs/DESIGN.md); flip them here when they do.

    # This machine is on battery about 5.8 h a day and has twice run down into
    # single digits, so the top 10% is capacity that gets used: 10 of the 13
    # outings in the week to 2026-09-30 started at the cap (upower history in
    # /var/lib/upower). 90 still keeps the cell off the top of the voltage
    # curve, which is where most of the calendar aging happens.
    batteryLimit = 90;
    # The built-in speakers have a ~65 dB range fed by a cubic volume slider, so
    # the bottom 40% of the slider is inaudible. The EasyEffects chain lifts the
    # average level so low/mid settings are usable — see that repo's nix/audio.nix.
    speakerDsp = true;
    # applyMethod stays "temporary" — see the option's warning: a persistent
    # apply makes gnome-shell prompt "Keep display settings?" every time, which
    # is unusable for a daemon that applies on every dock, undock and resume.
  };
}
