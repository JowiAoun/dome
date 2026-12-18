{
  # User configuration template - copied to user-config.nix by bootstrap.sh
  # DO NOT commit user-config.nix - it may contain personal information
  name = "Jowi Aoun";
  email = "83415433+JowiAoun@users.noreply.github.com";
  
  # Module selections - chosen during bootstrap
  modules = {
    python = false;
    node = false;
    java = false;
    ai = true;
    cloud = true;   # gcloud (official, latest), aws, az, terraform, pulumi, kubectl
    apps = false;    # Desktop apps (Brave, Discord, draw.io) + desktop integration
    tinyproxy = false;  # Local HTTP/HTTPS proxy as a user service on 127.0.0.1:8888.
                        # Nothing uses it unless pointed at it. See modules/tinyproxy.nix.
  };

  # Apps the machine already has from apt/snap/flatpak - the apps module leaves
  # these completely alone. Filled in by ./setup.sh --sync-apps-skip.
  appsSkip = [ ];

  # Flatpak apps to install system-wide from Flathub, by application id. Needs
  # `flatpak = true;` below. Find an id with `flatpak search <name>`; installed
  # apps are detected by --sync-apps-skip, so Nix never adds a second copy.
  #   flatpakApps = [ "com.spotify.Client" "org.videolan.VLC" ];
  flatpakApps = [ ];

  # System-layer switches. These live outside `modules` because the root layer
  # (system/*.sh) reads them with sed, not Nix - they install things Nix cannot
  # provide on Ubuntu (a systemd daemon, a group, a .deb).
  dockerEngine = true;    # Docker Engine (CE) from Docker's apt repo: dockerd + docker + compose/buildx plugins
  tailscale = true;       # Tailscale from its own apt repo: the tailscaled service, and the tailscale CLI without
                          # sudo. Joins nothing until you run `tailscale up`. See system/62-tailscale.sh.
  dockerDesktop = false;  # Docker Desktop GUI: ~450 MB download, needs KVM
  claudeDesktop = true;   # Claude desktop app (Linux beta) from Anthropic's signed apt repo
  codexDesktop = true;    # Codex desktop app (inside OpenAI's ChatGPT app, Linux preview) from
                          # OpenAI's signed apt repo, ~1.6 GB. See system/73-codex-desktop.sh.
  openWhispr = true;      # OpenWhispr voice-to-text dictation, from the vendor's GitHub
                          # release (.deb). x64 Linux only, and a ~1 GB install — the
                          # script refuses rather than filling a small disk.
  hyperframes = true;     # HyperFrames Studio, HeyGen's app for making videos from
                          # HTML with an agent, from the vendor's .deb (~650 MB).
                          # It updates itself after that. See system/74-hyperframes.sh.
  braveBrowser = true;    # Brave from Brave's signed apt repo, upgraded to the newest
                          # published build on every `sudo make system` instead of
                          # freezing at the flake pin
  braveManagedPolicy = true;  # Brave's settings as enterprise policy in /etc (survives
                              # updates, cannot drift): Leo, Wallet, Rewards, VPN, News
                              # and Web Discovery off. See system/79-brave-policy.sh.
  geckoPolicy = true;         # Firefox and Thunderbird settings as enterprise policy in
                              # /etc: middle-click autoscroll on, matching what
                              # modules.apps.chromiumFlags does for the Chromium apps, so
                              # middle click pans instead of pasting everywhere. See
                              # system/77-gecko-policy.sh.
  flatpak = true;         # Flatpak plus the Flathub remote, system-wide, and the
                          # GNOME Software plugin when that store is installed.
                          # Installing it costs ~20 MB and no apps: nothing is
                          # fetched until flatpakApps below names something.
                          # See system/82-flatpak.sh.
  gameMode = false;       # Feral GameMode: /etc/gamemode.ini plus a CurseForge launcher
                          # that starts the game through gamemoderun. Moves the CPU
                          # governor to performance while a game is running (gamemode's
                          # own iGPU logic backs off again when the integrated GPU is the
                          # bottleneck, which it is on Meteor Lake).
                          # TRADEOFF: more heat, more fan, less battery while playing.
                          # See system/86-gamemode.sh and modules/gaming.nix.
  loginPinLength = 0;     # Log in without pressing Enter: the login and lock screen
                          # submit the password by themselves once it reaches exactly
                          # this many characters, the way a Windows Hello PIN does.
                          # 0 = off (press Enter as usual); otherwise 4-64, and it
                          # MUST equal your real password length.
                          # SECURITY TRADEOFF: anyone holding the machine can learn
                          # how long your password is, by typing until it submits
                          # itself. A short one is also your sudo password, and a
                          # program running as you can work it out from your login
                          # keyring with no lockout, then get root with it.
                          # Set loginRateLimit below when using a short one.
                          # See system/87-login-pin.sh.
  loginRateLimit = false; # Lock the login and lock screen after 8 failed passwords,
                          # for 15 minutes (pam_faillock). Ubuntu ships NO lockout at
                          # all, so guessing is otherwise unlimited. sudo, polkit and
                          # the TTYs get their own count: 10 failures, 10 minutes. One
                          # never locks the other, so a locked screen is still fixed
                          # with `sudo faillock --user $USER --reset`.
                          # See system/88-faillock.sh.
  tpmAutoUnlock = false;  # Enroll the LUKS root into the TPM (Clevis, PCR 7) so boot
                          # skips the passphrase. Keeps the passphrase as a fallback.
                          # SECURITY TRADEOFF: anyone who powers the machine on reaches
                          # the login screen without the disk passphrase, and someone
                          # holding the laptop can change the unencrypted initramfs in
                          # /boot to get the disk key, unless tpmStrictBoot is on.
                          # Off by default; opt in deliberately. See system/96-tpm-unlock.sh.
  tpmStrictBoot = false;  # With tpmAutoUnlock: also seal the key to the kernel, initramfs
                          # and boot command line (PCRs 8 and 9), so a stolen laptop with
                          # a swapped initramfs gets nothing. Each kernel update then asks
                          # for the passphrase once, then `sudo clevis luks regen`.

  # Machine name - applied to /etc/hostname, the GNOME "Device Name" and
  # /etc/hosts. Empty leaves whatever the machine is already called.
  hostName = "";

  # Host profile - selects hosts/<name> for BOTH layers (Nix + system/):
  #   "generic"      any non-Duo machine (WSL, Codespaces, plain Linux)
  #   "zenbook-duo"  the ASUS Zenbook Duo (2024) UX8406MA laptop
  #   "homeserver"   a headless server you reach over SSH (user layer only)
  hostProfile = "generic";

  # Environment detection - auto-detected by bootstrap
  environment = {
    isCodespaces = false;
    isWSL = true;
    username = "user";
    homeDirectory = "/home/user";
  };
  
  # Additional user preferences
  gitDefaultBranch = "main";
  gitEditor = "vim";
  
  # Development environment preferences
  preferredShell = "zsh";
  preferredEditor = "vim";
}