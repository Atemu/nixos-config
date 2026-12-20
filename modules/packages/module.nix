{
  pkgs,
  config,
  lib,
  ...
}:

let
  this = config.custom.packages;

  customEmacs = config.services.emacs.package;

  customHunspell =
    let
      withDicts =
        if lib.versionAtLeast lib.trivial.release "25.11" then
          pkgs.hunspell.withDicts
        else
          fun: pkgs.hunspellWithDicts (fun pkgs.hunspellDicts);
    in
    withDicts (
      dicts: with dicts; [
        (en_GB-large.overrideAttrs (prev: {
          # Make dict able to detect contractions (I've, doesn't etc.) as words
          postInstall = prev.postInstall or "" + ''
            substituteInPlace $out/share/hunspell/en_GB.aff --replace-fail "WORDCHARS 0123456789" "WORDCHARS 0123456789'"
          '';
        }))
        de_DE
      ]
    );

  cyme-lsusb = pkgs.writeShellApplication {
    name = "lsusb";
    text = ''
      exec ${lib.getExe pkgs.cyme} --lsusb --config <(echo {}) "$@"
    '';
  };

  # Packages to always install.
  common =
    [
      customEmacs
      customHunspell
      cyme-lsusb
    ]
    ++ (with this.lix.packages; [
      colmena
      nix-direnv
      nix-init
      nixpkgs-review
    ])
    ++ (with pkgs; [
      acpi
      aria2
      arping
      b3sum
      bash-completion
      bat
      bc
      binutils # strings
      borgbackup
      bottom
      btdu
      btop
      btrfs-progs
      cifs-utils
      complete-alias
      compsize
      cryptsetup
      curl
      cyme
      ddrescue
      delta
      diceware
      dmidecode
      dos2unix
      duf
      dumbpipe
      efibootmgr
      ethtool
      exiftool
      fd
      ffmpeg
      file
      gh
      git
      git-annex
      git-remote-gcrypt
      gnupg
      hdparm
      hyfetch
      hyperfine
      iftop
      iotop
      iperf
      iw
      jc
      jq
      killall
      ldns # drill
      libarchive
      litecli
      lm_sensors
      lsof
      lz4
      magic-wormhole
      magic-wormhole-rs
      man-pages
      mediainfo
      mosh
      mtr
      ncdu
      ncpamixer
      netcat-gnu
      nethogs
      nix-bash-completions
      nix-diff
      nix-index
      nix-output-monitor
      nix-tree
      nixd
      nixfmt-rfc-style
      nmap
      numbat
      nushell
      onefetch
      p7zip
      pandoc
      pciutils
      pgformatter
      pstree
      pv
      qrencode
      ripgrep
      rsync
      smartmontools
      smem
      sqlite-interactive
      sshfs
      stress
      sysstat
      systemctl-tui
      tcpdump
      tio
      tmux # This should be configured via the module instead
      traceroute
      tree
      unzip
      vim
      vmtouch
      wakeonlan
      wget
      which
      whois
      wol
      yq
      yt-dlp
      ytcast
      zip
      zstd
    ])
    ++ (with config.boot.kernelPackages; [
      cpupower
      perf
    ])
    ++ lib.optionals pkgs.stdenv.hostPlatform.isx86 (
      with pkgs;
      [
        memtest_vulkan
      ]
    );

  # Packages to install if X is not enabled.
  noX = with pkgs; [
    rxvt-unicode-unwrapped.terminfo
  ];

  # Packages to install if X is enabled.
  x =
    with pkgs;
    let
      customLibrewolf = config.programs.firefox.package;
      customMpv = mpv.override {
        scripts = [
          mpvScripts.sponsorblock-minimal
        ];
      };
      # Prefer normal steam-run if it exists
      steam-run-low-prio = lib.lowPrio steam-run-free;
    in
    [
      alacritty
      android-tools
      bluetuith
      calibre
      cargo
      customLibrewolf
      customMpv
      direnv
      gcc # For rust
      kicad-small
      kotlin-language-server
      libnotify
      libreoffice
      lxrandr
      lyto
      mlterm
      mumble
      openswitcher
      pavucontrol
      planify
      protonvpn-gui
      python3
      rust-analyzer
      rustc
      rustfmt
      scrcpy
      shellcheck
      signal-desktop
      spotify
      steam-run-low-prio
      tor-browser
      wlr-randr
      xclip
      xcursor-viewer
      xorg.xev
    ];
in
{
  options.custom.packages = {
    enable = lib.mkEnableOption "my set of system packages";

    allowedUnfree = lib.mkOption {
      description = "package names of unfree packages that are allowed";
      default = [ ];
      type = with lib.types; listOf str;
    };

    lix.packages = lib.mkOption {
      default = pkgs.lixPackageSets.lix_2_95;
      type = with lib.types; attrsOf package;
    };
  };

  config = lib.mkIf this.enable {
    nixpkgs.config.allowUnfreePredicate =
      pkg: builtins.elem (lib.getName pkg) config.custom.packages.allowedUnfree;

    # :(
    custom.packages.allowedUnfree = lib.mkIf config.custom.desktop.enable [
      "spotify"
    ];

    programs.firefox.package = pkgs.librewolf.override (prev: {
      cfg = prev.cfg or { } // {
        # No 700MiB mbrola-voices in my closure please
        speechSynthesisSupport = false;
      };
    });

    # List of packages installed in system profile.
    environment.systemPackages = (
      # If the host config enables X, X packages are also imported
      common ++ (if config.custom.desktop.enable then x else noX)
    );
  };
}
