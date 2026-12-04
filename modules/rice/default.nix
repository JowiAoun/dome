# How the desktop looks: colours, fonts, icons, wallpaper and the shell's
# styling. README.md next to this file has the rules and where to look for ideas.
#
# Two parts. The starting look applies to every machine with GNOME: dark mode,
# seeded once. The rice itself goes behind modules.rice.enable, which
# hosts/zenbook-duo turns on, so one line turns all of it off.
{ lib, pkgs, ... }:

{
  options.modules.rice.enable = lib.mkEnableOption ''
    the rice, this repo's own look for the GNOME desktop. The rules are in
    modules/rice/README.md. Off leaves the stock Ubuntu look in dark mode
  '';

  config = {
    # Seed GNOME dark mode ONCE, at first setup — not a pinned dconf.settings entry.
    #
    # It writes the dark keys only when the desktop has never expressed an
    # appearance preference (color-scheme still at GNOME's 'default', i.e. unset).
    # The instant you have chosen dark OR light yourself, color-scheme is no longer
    # 'default', so this never runs again and never overrides your choice — which
    # is the whole point of a seed versus a pin. A machine already set up (this one)
    # is left exactly as-is.
    #
    # color-scheme is the portable switch (Shell + libadwaita/GTK4); the Yaru-dark
    # gtk/icon themes dress legacy GTK3 apps on Ubuntu and fall back harmlessly
    # elsewhere. dconf writes straight to the database GNOME reads — the same
    # ${pkgs.dconf}/bin/dconf home-manager's own dconf.settings uses. Skipped when
    # there is no session bus (headless/first-boot install); it then seeds on the
    # first `make home` run inside the GNOME session.
    home.activation.seedDarkMode = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [ -n "''${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
        _dconf=${pkgs.dconf}/bin/dconf
        _cur="$("$_dconf" read /org/gnome/desktop/interface/color-scheme 2>/dev/null || true)"
        if [ -z "$_cur" ] || [ "$_cur" = "'default'" ]; then
          run "$_dconf" write /org/gnome/desktop/interface/color-scheme "'prefer-dark'"
          run "$_dconf" write /org/gnome/desktop/interface/gtk-theme    "'Yaru-dark'"
          run "$_dconf" write /org/gnome/desktop/interface/icon-theme   "'Yaru-dark'"
        fi
      fi
    '';
  };
}
