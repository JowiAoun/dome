# Mailspring's starting settings, and its login entry kept pointing at the
# installed copy. The app itself comes from modules/apps.nix.
{ lib, pkgs, ... }:

let
  conf = "$HOME/.config/Mailspring/config.json";
  autostart = "$HOME/.config/autostart/Mailspring.desktop";

  # menubarStyle: "hamburger", the default, draws Mailspring's own title bar
  # with the window buttons on the left, wherever GNOME puts them. "autohide"
  # uses the normal window frame, buttons on the right, and shows the menu bar
  # when Alt is pressed.
  #
  # themes: ui-automatic follows GNOME's light and dark switch. Mailspring
  # writes ["ui-light"] there at first start, so that value counts as unset.
  #
  # Each key is set only while it is missing, so a choice made later in
  # Preferences stays.
  seed = pkgs.writeText "mailspring-seed.jq" ''
    .["*"].core.workspace.menubarStyle //= "autohide"
    | if (.["*"].core.themes // ["ui-light"]) == ["ui-light"]
      then .["*"].core.themes = ["ui-automatic"] else . end
  '';
in
{
  # No menu bar at all, not even on Alt. "autohide" above keeps the normal
  # window frame but shows File, Edit and the rest when Alt is pressed, and
  # Mailspring has no setting to turn that off on Linux. Its Windows build
  # hides the bar with setMenuBarVisibility(false) (src/app-env.js), so this
  # small package does the same in every Mailspring window. Mailspring loads
  # anything in ~/.config/Mailspring/packages. Keyboard shortcuts still work,
  # and on Wayland the toolbar keeps its menu button for everything in the bar.
  home.file.".config/Mailspring/packages/dome-hide-menubar/package.json".text = builtins.toJSON {
    name = "dome-hide-menubar";
    version = "1.0.0";
    main = "./main.js";
    description = "Hides the menu bar, including on Alt";
    license = "GPL-3.0-or-later";
    private = true;
    engines.mailspring = "*";
    syncInit = true;
    windowTypes.all = true;
  };
  home.file.".config/Mailspring/packages/dome-hide-menubar/main.js".text = ''
    module.exports = {
      activate() {
        const win = AppEnv.getCurrentWindow();
        win.setAutoHideMenuBar(false);
        win.setMenuBarVisibility(false);
      },
      deactivate() {},
    };
  '';

  # Mailspring writes config.json itself, so it cannot be a read-only link
  # from the store. It reads the file once at start and writes its own copy
  # back on every change, with no watch on the file, so an edit made while it
  # runs is lost. The merge waits until it is closed.
  home.activation.mailspringSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    export PATH="${lib.makeBinPath [ pkgs.jq pkgs.coreutils pkgs.procps ]}:$PATH"
    _conf="${conf}"

    if [ ! -e "$_conf" ]; then
      :   # Mailspring has not run yet. Its first start writes the file, and the next switch fills it in
    elif ! jq -e . "$_conf" >/dev/null 2>&1; then
      echo "⚠️ $_conf is not readable JSON, so it is left alone" >&2
    elif [ "$(jq -c -f ${seed} "$_conf")" = "$(jq -c . "$_conf")" ]; then
      :   # already set, so the file and its mtime stay as they are
    elif pgrep -f -- '-mailspring-[0-9][^ ]*/share/mailspring/' >/dev/null 2>&1; then
      echo "ℹ️ Mailspring is open, so its window and theme settings wait. Quit it from its menu (closing the window keeps it running), then run 'make home'"
    elif [ -n "''${DRY_RUN_CMD:-}" ]; then
      echo "(dry run) would set Mailspring's window frame and theme in $_conf"
    else
      # Temp file beside the target, so the swap is one rename, and only
      # non-empty jq output replaces it: the file holds every account's setup.
      tmp="$(mktemp "$_conf.XXXXXX")"
      if jq -f ${seed} "$_conf" > "$tmp" 2>/dev/null && [ -s "$tmp" ]; then
        mode="$(stat -c '%a' "$_conf" 2>/dev/null || echo 644)"
        mv "$tmp" "$_conf" && chmod "$mode" "$_conf"
        echo "✅ Mailspring: normal window frame (buttons on the right), theme follows dark mode"
      else
        rm -f "$tmp"
        echo "⚠️ could not update $_conf, so it is left alone" >&2
      fi
    fi
  '';

  # "Launch on system start" in Mailspring's Preferences writes this file with
  # the full store path of the copy that was running. A later update and
  # `make gc` delete that path, and the entry stops working with no message.
  # So the path is moved to the current copy on every switch. The file stays
  # Mailspring's: switching the option off deletes it, and nothing here makes
  # it again.
  home.activation.mailspringAutostart = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    _as="${autostart}"
    if [ -f "$_as" ] && [ ! -L "$_as" ]; then
      _fixed="$(${pkgs.gnused}/bin/sed -E 's#/nix/store/[a-z0-9]{32}-mailspring-[^/]+/#${pkgs.mailspring}/#g' "$_as")"
      if [ "$_fixed" != "$(cat "$_as")" ]; then
        if [ -n "''${DRY_RUN_CMD:-}" ]; then
          echo "(dry run) would point $_as at ${pkgs.mailspring}"
        else
          printf '%s\n' "$_fixed" > "$_as"
          echo "✅ Mailspring's login entry now starts the installed copy"
        fi
      fi
    fi
  '';
}
