# Trading: MotiveWave, and what you need to write your own studies for it.
#
# README.md next to this file has the commands. hosts/zenbook-duo turns this on.
{ config, lib, pkgs, ... }:

let
  cfg = config.modules.trading;

  # MotiveWave ships for Linux as a .deb that puts everything in
  # /usr/share/motivewave, Java 27 runtime included, plus a postinst that links
  # /usr/bin/motivewave. Here it is unpacked into the store instead, so it needs
  # no root and updates with the rest of the repo. To move to a new version,
  # copy the Linux link from motivewave.com/download.htm (it redirects to
  # downloads.motivewave.com/builds/<build>/motivewave_<version>_amd64.deb),
  # then change `build`, `version` and the hash (`nix-prefetch-url <url>`).
  #
  # Its binaries run as they are: Ubuntu has the libraries the runtime and
  # JavaFX ask for (GTK 3, OpenGL, ALSA), the same as for the .deb.
  motivewave = pkgs.stdenvNoCC.mkDerivation rec {
    pname = "motivewave";
    version = "7.1.6";
    build = "650";
    src = pkgs.fetchurl {
      url = "https://downloads.motivewave.com/builds/${build}/motivewave_${version}_amd64.deb";
      hash = "sha256-m00/jES/JMLF13VclnZ4j17pbsGbA2cZC8aQkgP/NQ0=";
    };

    nativeBuildInputs = [ pkgs.dpkg pkgs.makeWrapper ];
    unpackPhase = "dpkg-deb -x $src .";
    dontBuild = true;
    # The bundled runtime is a finished build from MotiveWave. Stripping or
    # rewriting its ELF files could break it, and nothing here needs that.
    dontStrip = true;
    dontPatchELF = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/share $out/bin
      cp -r usr/share/motivewave $out/share/

      # run.sh has the install folder written into it.
      substituteInPlace $out/share/motivewave/run.sh \
        --replace-fail 'SCRIPTDIR="/usr/share/motivewave"' "SCRIPTDIR=\"$out/share/motivewave\""

      # run.sh guesses the display scale with gsettings, bc and xrandr. Ubuntu
      # has all three, and these are the fallback. The library variables a Nix
      # app passes on would make the runtime load Nix's libraries against
      # Ubuntu's glibc, so they are dropped.
      makeWrapper $out/share/motivewave/run.sh $out/bin/motivewave \
        --suffix PATH : ${lib.makeBinPath [ pkgs.bc pkgs.xrandr pkgs.gawk ]} \
        --unset LD_LIBRARY_PATH --unset GIO_MODULE_DIR --unset GIO_EXTRA_MODULES \
        --unset GTK_PATH --unset GDK_PIXBUF_MODULE_FILE
      runHook postInstall
    '';

    meta = {
      description = "Charting and trading platform";
      homepage = "https://www.motivewave.com";
      license = lib.licenses.unfree;
      platforms = [ "x86_64-linux" ];
      mainProgram = "motivewave";
    };
  };

  appDir = "${motivewave}/share/motivewave";

  # The SDK targets Java 25: mwave_sdk.jar holds class files of version 69.
  # This JDK compiles studies only. It is not put on PATH, so it never
  # competes with the JDK from modules.java.
  studiesJdk = pkgs.jdk25;
  jdkLink = "${config.xdg.dataHome}/motivewave-sdk/jdk";

  # Studies compile against the SDK from MotiveWave's sample project, which
  # mw-studies downloads once. The mwave_sdk.jar inside the app is stripped for
  # running only: its Enums type lists no nested types, so javac reports
  # "cannot find symbol: variable BarInput", MotiveWave's own samples included
  # (checked with 7.1.6). The sample's jar is the full one. It is not fetched
  # here, because its link carries no version, and a changed file would fail
  # the hash and stop `make home`.
  mwStudies = pkgs.writeShellApplication {
    name = "mw-studies";
    runtimeInputs = [ studiesJdk pkgs.coreutils pkgs.findutils pkgs.curl pkgs.unzip ];
    text = ''
      SDK_HOME="''${XDG_DATA_HOME:-$HOME/.local/share}/motivewave-sdk"
      MW_SDK="''${MW_SDK:-$SDK_HOME/mwave_sdk.jar}"
      MW_JDK="${studiesJdk}/lib/openjdk"
      # What editor settings point at: a link the switch keeps on the current
      # JDK, so a project still works after `make gc`.
      MW_JDK_LINK="${jdkLink}"
      MW_TEMPLATE="${./studies-template}"
      export SDK_HOME MW_SDK MW_JDK MW_JDK_LINK MW_TEMPLATE
      ${builtins.readFile ./mw-studies.sh}
    '';
  };
in
{
  options.modules.trading.enable = lib.mkEnableOption ''
    trading tools: MotiveWave, and the mw-studies command to build your own
    studies for it. modules/trading/README.md has the details
  '';

  config = lib.mkIf cfg.enable {
    home.packages = [ motivewave mwStudies ];

    # See jdkLink. mw-studies saves the SDK jar in the same folder.
    home.file."${lib.removePrefix "${config.home.homeDirectory}/" jdkLink}".source =
      "${studiesJdk}/lib/openjdk";

    # Written by hand into ~/.local/share/applications, with full paths, like
    # the apps in modules/apps.nix. The .deb's own entry points at
    # /usr/bin/motivewave, which only its postinst makes.
    home.file.".local/share/applications/motivewave.desktop".text = ''
      [Desktop Entry]
      Version=1.0
      Type=Application
      Name=MotiveWave
      Comment=Charting and trading platform
      Exec=${motivewave}/bin/motivewave
      Icon=${appDir}/icons/mwave_256x256.png
      Terminal=false
      Categories=Office;Finance;
      Keywords=trading;charts;stocks;futures;forex;
      StartupWMClass=MotiveWave
    '';

    # MotiveWave loads compiled studies from "~/MotiveWave Extensions": loose
    # classes from dev/, jars from lib/. It checks for changes when
    # .last_updated is touched, which `mw-studies build` does.
    home.activation.motivewaveExtensions = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run mkdir -p "$HOME/MotiveWave Extensions/dev" "$HOME/MotiveWave Extensions/lib"
    '';
  };
}
