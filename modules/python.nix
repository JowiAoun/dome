{ config, lib, pkgs, ... }:

let
  cfg = config.modules.python;

  # Held at 3.13 while nixpkgs' python3 is 3.14 (2026-11-21 pin). The venvs in
  # ~/p link to this interpreter and keep their packages under lib/python3.13,
  # so a 3.14 here breaks each of them until it is rebuilt (four of them on
  # 2026-11-22). PYTHONPATH below follows this too.
  pythonPkg = pkgs.python313;

  # Libraries that pip wheels (numpy, opencv, pytorch, manim) expect from the
  # system. This Python loads them with Nix's own loader, which never looks in
  # /usr/lib, so its wrapper puts these on LD_LIBRARY_PATH. Only the Python
  # processes get them: exported from the shell, they reached every Ubuntu
  # program too, and once the Nix glib needed a newer glibc than Ubuntu's,
  # gsettings, dconf, gio, flatpak, nautilus and pkexec stopped starting from a
  # terminal (glib 2.90.0 wants GLIBC_2.43, Ubuntu 24.04 has 2.39; measured
  # 2026-11-22). Venvs made from this Python run through the same wrapper, so
  # they get the libraries too.
  wheelLibs = lib.makeLibraryPath [
    pkgs.stdenv.cc.cc.lib  # libstdc++
    pkgs.zlib
    pkgs.libGL
    pkgs.glib              # libgthread (opencv)
    pkgs.cairo             # manim
    pkgs.pango             # manim
    (pkgs.libx11 or pkgs.xorg.libX11)
    (pkgs.libxext or pkgs.xorg.libXext)
    (pkgs.libxrender or pkgs.xorg.libXrender)
    (pkgs.libxi or pkgs.xorg.libXi)
    (pkgs.libsm or pkgs.xorg.libSM)
    (pkgs.libice or pkgs.xorg.libICE)
    pkgs.fontconfig
    pkgs.freetype
    pkgs.libxkbcommon
    pkgs.dbus
    pkgs.nss
    pkgs.nspr
    pkgs.expat
    pkgs.alsa-lib
  ];

  # The wrapper's LD_LIBRARY_PATH would still reach every program Python
  # starts: `duo` is a Python script, and the Ubuntu python3 it runs for
  # PyGObject failed on the Nix glib the same way (2026-11-22). This library
  # is preloaded into the Python process and, as it loads, takes back what the
  # wrapper added to LD_LIBRARY_PATH and LD_PRELOAD. The loader has read both
  # by then and keeps its own copy, so this process still finds wheelLibs,
  # while what it starts sees the environment the user had.
  scopedLibs = pkgs.runCommandCC "python-scoped-library-path" { } ''
    mkdir -p $out/lib
    cat > scope.c <<'EOF'
    #include <stdlib.h>
    #include <string.h>

    /* Remove `ours` from the front of the variable, where makeWrapper's
       --prefix put it, and leave anything after it as it was. */
    static void take_back(const char *var, const char *ours) {
      const char *v = getenv(var);
      size_t n = strlen(ours);
      if (!v || strncmp(v, ours, n) != 0) return;
      if (v[n] == '\0') { unsetenv(var); return; }
      if (v[n] == ':') setenv(var, v + n + 1, 1);
    }

    __attribute__((constructor)) static void scope(void) {
      take_back("LD_LIBRARY_PATH", WHEEL_LIBS);
      take_back("LD_PRELOAD", SELF);
    }
    EOF
    $CC -shared -fPIC -O2 -Wall -Werror \
      -DWHEEL_LIBS='"${wheelLibs}"' \
      -DSELF="\"$out/lib/libpython-scoped-library-path.so\"" \
      -o $out/lib/libpython-scoped-library-path.so scope.c
  '';

  pythonEnv = pythonPkg.buildEnv.override {
    extraLibs = with pythonPkg.pkgs; [ pip virtualenv setuptools ];
    makeWrapperArgs = [
      "--prefix" "LD_LIBRARY_PATH" ":" wheelLibs
      "--prefix" "LD_PRELOAD" ":" "${scopedLibs}/lib/libpython-scoped-library-path.so"
    ];
  };
in
{
  config = lib.mkIf cfg.enable {
    home.packages = with pkgs; [
      pythonEnv
      pyenv
      pipx
    ];

    # VS Code extensions for Python development
    programs.vscode = lib.mkIf config.programs.vscode.enable {
      profiles.default = {
        extensions = with pkgs.vscode-extensions; [
          ms-python.python
          ms-python.vscode-pylance
          ms-python.black-formatter
          ms-python.flake8
        ];

        userSettings = {
          "python.defaultInterpreterPath" = "python";
          "python.terminal.activateEnvironment" = true;
          "python.venvPath" = "./venv";
          "python.venvFolders" = [ "envs" ".pyenv" ".direnv" "venv" ".venv" ];
          "python.analysis.autoSearchPaths" = true;
          "python.analysis.extraPaths" = [];
          "python.analysis.autoImportCompletions" = true;
        };
      };
    };

    home.sessionVariables = {
      # Derive the interpreter dir from the package so it never drifts (was a
      # hardcoded python3.11 while the interpreter was 3.13, a dead path).
      # Append the existing value only when there IS one: a bare ":$PYTHONPATH"
      # leaves a trailing colon when it is unset (the normal case at login), and
      # CPython reads an empty PYTHONPATH entry as the CURRENT DIRECTORY — so a
      # stray requests.py in whatever directory you happen to be in would shadow
      # the real module for every python process. Same idiom home.nix uses for
      # LD_LIBRARY_PATH/PKG_CONFIG_PATH.
      PYTHONPATH = "$HOME/.local/${pythonPkg.sitePackages}\${PYTHONPATH:+:$PYTHONPATH}";
      PYENV_ROOT = "$HOME/.pyenv";
    };

    home.file.".config/pycodestyle".text = ''
      [pycodestyle]
      max-line-length = 88
      ignore = E203,W503
    '';

    programs.bash.shellAliases = lib.mkIf config.programs.bash.enable {
      py = "python3";
      pip = "python3 -m pip";
      venv = "python3 -m venv";
    };

    # Initialize pyenv in shell
    programs.bash.initExtra = lib.mkIf config.programs.bash.enable ''
      # Initialize pyenv
      if command -v pyenv >/dev/null 2>&1; then
        export PYENV_ROOT="$HOME/.pyenv"
        export PATH="$PYENV_ROOT/bin:$PATH"
        eval "$(pyenv init - bash)"
        # pyenv-virtualenv is an optional plugin (cloned by the activation below);
        # only initialize it once present, else it errors on every new shell.
        if [ -d "$PYENV_ROOT/plugins/pyenv-virtualenv" ]; then
          eval "$(pyenv virtualenv-init -)"
        fi
      fi
    '';

    programs.zsh.initContent = lib.mkIf config.programs.zsh.enable ''
      # Initialize pyenv
      if command -v pyenv >/dev/null 2>&1; then
        export PYENV_ROOT="$HOME/.pyenv"
        export PATH="$PYENV_ROOT/bin:$PATH"
        eval "$(pyenv init - zsh)"
        # pyenv-virtualenv is an optional plugin (cloned by the activation below);
        # only initialize it once present, else it errors on every new shell.
        if [ -d "$PYENV_ROOT/plugins/pyenv-virtualenv" ]; then
          eval "$(pyenv virtualenv-init -)"
        fi
      fi
    '';

    # Install the pyenv-virtualenv plugin (provides `pyenv virtualenv` and the
    # `virtualenv-init` used above), mirroring the node-build clone in node.nix.
    # Honors DRY_RUN_CMD (a dry-run switch must not clone into $HOME) and never
    # aborts the switch on a network failure — the activation script runs under
    # `set -eu -o pipefail`, so an unguarded failed clone would kill every later
    # activation entry and leave a half-applied generation. Same shape as
    # ai.nix's installClaudeCode.
    home.activation.pyenvPlugins = lib.hm.dag.entryAfter ["writeBoundary"] ''
      PYENV_ROOT="$HOME/.pyenv"
      PLUGIN_DIR="$PYENV_ROOT/plugins/pyenv-virtualenv"
      if [ ! -d "$PLUGIN_DIR" ]; then
        if [ -n "''${DRY_RUN_CMD:-}" ]; then
          echo "(dry run) would clone pyenv-virtualenv into $PLUGIN_DIR"
        else
          echo "Installing pyenv-virtualenv plugin for pyenv..."
          mkdir -p "$PYENV_ROOT/plugins"
          if ${pkgs.git}/bin/git clone https://github.com/pyenv/pyenv-virtualenv.git "$PLUGIN_DIR"; then
            echo "pyenv-virtualenv plugin installed"
          else
            echo "⚠️ pyenv-virtualenv clone failed (network?) — re-run 'make home' later" >&2
          fi
        fi
      fi
    '';
  };
}