{
  description = "Personal dotfiles configuration with Home Manager";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # A second nixpkgs pin used ONLY for Ghostty (overlaid onto pkgs.ghostty
    # below). It tracks the same nixos-unstable channel but is locked on its own,
    # so `nix flake update nixpkgs-ghostty` bumps the terminal to the latest
    # release without churning every other package in the main pin. Ghostty moves
    # fast and its newer versions carry features this repo relies on (e.g. the GTK
    # performable-paste passthrough in 1.3.0 that makes Ctrl+V image paste reach
    # Claude Code), so it is kept deliberately current.
    nixpkgs-ghostty.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Same trick for Audacity, and for the same reason: the main pin carries
    # 3.7.7 while upstream is on 4.0.0, the Qt rewrite. Locked on its own so
    # `nix flake update nixpkgs-audacity` moves the editor without dragging
    # every other package along. To go back to the conservative 3.7.x line,
    # drop the overlay entry below rather than editing this URL.
    nixpkgs-audacity.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Inkscape and its MCP server (pkgs/inkscape-mcp.nix), on their own pin too.
    # The main pin carries Inkscape 1.4.2 and a fastmcp too old for the server,
    # which upstream tests on 1.4.4. Bump both with `nix flake update nixpkgs-inkscape`.
    nixpkgs-inkscape.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Hardware support for the ASUS Zenbook Duo (2024): the dock policy, the
    # keyboard hotkeys and backlight, speaker voicing, battery limit. It is its
    # own project so anyone can install it without this repo (or Nix at all);
    # hosts/zenbook-duo imports its home-manager module and
    # system/40-zenbook-duo.sh runs its root-level installer. Bump with
    # `nix flake update zenbook-duo` when the MODULE changes; the daemons run
    # live from the checkout (zenduo.repoPath), so tooling edits need no bump.
    zenbook-duo = {
      url = "github:JowiAoun/linux-on-zenbook-duo";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs@{ self, nixpkgs, nixpkgs-ghostty, nixpkgs-audacity, nixpkgs-inkscape, home-manager, ... }:
  let
    system = "x86_64-linux";
    # Take Ghostty from the newer pin; everything else stays on the main one.
    ghosttyOverlay = final: prev: {
      ghostty = (import nixpkgs-ghostty { inherit system; config.allowUnfree = true; }).ghostty;
    };
    audacityOverlay = final: prev: {
      audacity = (import nixpkgs-audacity { inherit system; }).audacity;
    };
    inkscapePkgs = import nixpkgs-inkscape { inherit system; };
    inkscapeOverlay = final: prev: {
      # An LD_LIBRARY_PATH holding another pin's libstdc++ (zsh exported one
      # for pip packages until 2026-11-22) stops this newer Inkscape from
      # starting. Nix binaries find their own libraries, so the wrapper clears it.
      inkscape = prev.symlinkJoin {
        name = "inkscape-${inkscapePkgs.inkscape.version}";
        paths = [ inkscapePkgs.inkscape ];
        nativeBuildInputs = [ prev.makeWrapper ];
        postBuild = ''
          rm "$out/bin/inkscape"
          makeWrapper ${inkscapePkgs.inkscape}/bin/inkscape "$out/bin/inkscape" --unset LD_LIBRARY_PATH
        '';
        inherit (inkscapePkgs.inkscape) version;
        # Not the whole meta: its outputsToInstall names a man output this lacks.
        meta = removeAttrs inkscapePkgs.inkscape.meta [ "outputsToInstall" ];
      };
      inkscape-mcp = inkscapePkgs.callPackage ./pkgs/inkscape-mcp.nix { inherit (final) inkscape; };
    };
    pkgs = import nixpkgs {
      inherit system;
      config.allowUnfree = true;
      overlays = [ ghosttyOverlay audacityOverlay inkscapeOverlay ];
    };

    # Legacy path only: username from the environment. Empty under pure
    # evaluation; kept until the username-keyed outputs below are retired.
    envUser = builtins.getEnv "USER";

    # Host-profile path (PLAN.md Phase G1): username/homeDirectory come from
    # user-config.nix (template fallback inside home.nix), so no environment
    # reads are needed. Select with: home-manager switch --flake .#<host>
    mkHome = host: home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      # Host profiles get the flake inputs, so hosts/zenbook-duo can import
      # the zenbook-duo module without this file knowing about it.
      extraSpecialArgs = { inherit inputs; };
      modules = [
        ./home.nix
        (./hosts + "/${host}/default.nix")
        {
          _module.args.userConfigPath = ./user-config.nix;
        }
      ];
    };

    # Legacy constructor for the username-keyed outputs.
    makeConfig = username: home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        ./home.nix
        {
          # Override username and home directory at runtime
          home.username = username;
          home.homeDirectory = if username == "codespace" then "/home/codespace" else "/home/${username}";

          # Pass user config explicitly to fix path resolution in flakes
          _module.args.userConfigPath = ./user-config.nix;
        }
      ];
    };
  in {
    homeConfigurations = {
      # Host-profile outputs — the modern path; add new machines as hosts/<name>.
      generic = mkHome "generic";
      zenbook-duo = mkHome "zenbook-duo";
      homeserver = mkHome "homeserver";

      # Legacy username-keyed outputs (WSL/Codespaces back-compat).
      default = makeConfig (if envUser != "" then envUser else "user");
      user = makeConfig "user";
      jaoun = makeConfig "jaoun";
      codespace = makeConfig "codespace";

      # Aliases for backward compatibility. These take a literal username: under
      # the pure evaluation that `path:.#...` refs use, envUser is always "",
      # which makes home.username empty and the configuration fail to evaluate —
      # so the aliases only LOOKED supported.
      vscode = makeConfig "vscode";
      codespaces = makeConfig "codespace";
    };
  };
}
