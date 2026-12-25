{ config, lib, pkgs, ... }:

# Read aloud: Super+Alt+R reads the selected text in any app, and Files'
# right-click Scripts menu has "Read aloud" for whole files. Press the shortcut
# again to stop. The voice is Kokoro, run on this computer through the voice
# tool from ~/p/tools; see read-aloud.py for why it skips the voice CLI.
let
  enable = config.modules.apps.enable;

  readAloud = pkgs.writeShellApplication {
    name = "read-aloud";
    runtimeInputs = with pkgs; [ coreutils util-linux xclip libnotify ];
    # pw-play is Ubuntu's, from /usr/bin, so it talks to the running PipeWire.
    text = ''
      export PATH="$PATH:/usr/bin"
      export READ_ALOUD_PY=${./read-aloud.py}
    '' + builtins.readFile ./read-aloud.sh;
  };

  mediaKeys = "org/gnome/settings-daemon/plugins/media-keys";
in
{
  config = lib.mkIf enable {
    home.packages = [ readAloud ];

    # Files lists each file in this folder under right-click > Scripts, by its
    # file name, so the name has to be the words shown in the menu.
    xdg.dataFile."nautilus/scripts/Read aloud".source = "${readAloud}/bin/read-aloud";

    dconf.settings = {
      "${mediaKeys}".custom-keybindings = [ "/${mediaKeys}/custom-keybindings/read-aloud/" ];
      "${mediaKeys}/custom-keybindings/read-aloud" = {
        name = "Read the selected text aloud (press again to stop)";
        command = "${readAloud}/bin/read-aloud";
        binding = "<Super><Alt>r";
      };
    };
  };
}
