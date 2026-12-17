{
  config,
  pkgs,
  lib,
  ...
}:

let
  this = config.custom.desktop;

  # Create a service that is part of the hyprland session
  # TODO this should probably be a generic option instead
  mkHyprSessionService =
    conf:
    lib.mkMerge [
      conf
      {
        wantedBy = [ "wayland-session@Hyprland.target" ];
        after = [ "wayland-wm@Hyprland.service" ]; # TODO should this be wayland-wm-env@Hyprland.service instead?
        before = [ "wayland-session@Hyprland.target" ];
        partOf = [ "wayland-session@Hyprland.target" ];
        serviceConfig = {
          Slice = "session.slice";
          Restart = "on-failure";
        };
      }
    ];
in

{
  imports = [
    ./river/rhine.nix
  ];

  options.custom.desktop = {
    enable = lib.mkEnableOption "my custom desktop";
    tablet = lib.mkEnableOption "tablet variant";
    hypr.enable = lib.mkEnableOption "hyprland variant";
    hypr.hypridle-power = lib.mkEnableOption ''
      a hypridle daemon that sets the power-profiles-daemon power profile to
      `power-saver` on 2s idle and restores it to `performance` when not idle.
    '';

    keyboard.layout.packages = {
      xkeyboard_config = lib.mkOption {
        default = pkgs.xorg.xkeyboardconfig.overrideAttrs (
          {
            patches ? [ ],
            ...
          }:
          {
            patches = patches ++ [
              # I only use - on L3 and ß is kinda hard to reach. Swap them.
              ./neo_qwertz_eszet.patch
              # The "-" button easily accessible from the numpad is actually a
              # different minus and that breaks things. Make it KP_Add instead.
              ./neo_minus_hyphen.patch
              # Put keypad divide and multiply on accessible keys. The upside down
              # marks get pushed one layer higher.
              ./neo_KP_Multiply_Divide_L4.patch
              # Have parens accessible L4
              ./neo_L4_parens.patch
              # Replace semicolon with something useful on L4
              ./neo_L4_percent.patch
            ];
          }
        );
        readOnly = true;
        internal = true;
      };
      libxkbcommon = lib.mkOption {
        default = pkgs.libxkbcommon.override { inherit (this.keyboard.layout.packages) xkeyboard_config; };
        readOnly = true;
        internal = true;
      };
    };
  };

  config = lib.mkIf this.enable (
    lib.optionalAttrs (lib.versionAtLeast lib.trivial.release "25.11") {
      boot.kernel.sysctl = {
        "kernel.sysrq" = 1;
      };

      services.pulseaudio.enable = false;
      services.pipewire.enable = true;
      services.pipewire.pulse.enable = true;
      services.pipewire.alsa.enable = true;
      services.pipewire.alsa.support32Bit = true;

      services.pipewire.wireplumber.extraConfig.bluetooth-no-hw-volume = {
        "monitor.bluez.properties" = {
          "bluez5.enable-hw-volume" = false;
        };
      };

      hardware.bluetooth.enable = lib.mkDefault true;

      # Upstream pipewire limits for realtime
      security.pam.loginLimits = [
        {
          domain = "@users";
          item = "rtprio";
          type = "-";
          value = "95";
        }
        {
          domain = "@users";
          item = "nice";
          type = "-";
          value = "-19";
        }
        {
          domain = "@users";
          item = "memlock";
          type = "-";
          value = "4194304";
        }
      ];

      # Disable annoying GUI password popup and console error message when using ssh
      programs.ssh.askPassword = "";

      services.xserver.enable = true;
      services.displayManager.gdm.enable = true;

      services.displayManager.defaultSession =
        if this.river.rhine.enable then
          "river-rhine-uwsm"
        else if this.hypr.enable then
          "Hyprland-uwsm"
        else if this.tablet then
          "gnome"
        else
          "none+i3";

      services.xserver.windowManager.i3.enable = true;
      services.xserver.windowManager.i3.extraPackages = with pkgs; [
        dmenu
        i3lock
      ];

      programs.sway.enable = true;
      programs.sway.extraPackages = with pkgs; [
        bemenu
        dunst
        foot
        qt5.qtwayland
        swaylock
        wl-clipboard
      ];
      programs.sway.extraSessionCommands = ''
        [ -e ~/.wprofile ] && source ~/.wprofile
      '';

      programs.hyprland.enable = this.hypr.enable;

      services.xserver.xkb.dir = "${this.keyboard.layout.packages.xkeyboard_config}/etc/X11/xkb";

      programs.hyprland.package = pkgs.hyprland.override {
        inherit (this.keyboard.layout.packages) libxkbcommon;
      };

      # TODO make hypr a sub-module
      programs.uwsm = lib.mkIf this.hypr.enable {
        enable = true;
        waylandCompositors.Hyprland = {
          binPath = lib.getExe config.programs.hyprland.package;
          prettyName = "Hyprland";
        };
      };

      systemd.user.services.xwayland-satellite = lib.mkIf this.hypr.enable (mkHyprSessionService {
        serviceConfig =
          let
            display = ":0";
          in
          {
            Type = "notify";
            ExecStart = "${lib.getExe pkgs.xwayland-satellite} ${display}";
            ExecStartPost = "systemctl --user set-environment DISPLAY=${display}";
            ExecStopPost = "systemctl --user unset-environment DISPLAY"; # Always executed!
          };

        unitConfig = {
          ConditionEnvironment = "WAYLAND_DISPLAY";
        };

        restartIfChanged = false;
      });

      systemd.user.services.hypridle = lib.mkIf this.hypr.enable (mkHyprSessionService {
        serviceConfig = {
          ExecStart = lib.getExe config.services.hypridle.package;
        };
        path = with pkgs; [
          bash
          brightnessctl
          config.programs.hyprland.package
          procps
          swaylock
        ];
      });

      # A second hypridle daemon that activates power savings after 2s of idle
      systemd.user.services.hypridle-power = lib.mkIf this.hypr.hypridle-power (mkHyprSessionService {
        serviceConfig = {
          # Quiet because I don't care about logging these actions and they're very frequent
          ExecStart = "${lib.getExe config.services.hypridle.package} -c ${./hypridle-power.conf} --quiet";
        };
        path = lib.mkForce [ config.services.power-profiles-daemon.package ];
        # Let the regular hypridle register itself first to avoid any issues/races
        after = [ "hypridle.service" ];
      });
      assertions = [
        {
          assertion = this.hypr.hypridle-power -> config.services.power-profiles-daemon.enable;
          message = "custom.desktop.hypr.hypridle-power requires power-profiles-deamon";
        }
      ];
      # power-profiles-daemon writes its state to disk every time it changes.
      # When it changes every few seconds, that's quite a lot of data it writes;
      # amplified by filesystem commit overhead.
      fileSystems."/var/lib/power-profiles-daemon" = lib.mkIf this.hypr.hypridle-power {
        device = "tmpfs";
        fsType = "tmpfs";
        options = [
          # Just a few dozen bytes large state file
          "size=1M"
        ];
      };

      systemd.user.services."i3bar-river" =
        lib.mkIf this.hypr.enable
        <| mkHyprSessionService {
          serviceConfig = {
            ExecStart = lib.getExe pkgs.i3bar-river;
          };
          path = with pkgs; [
            i3status-rust
            runtimeShellPackage # needs to exec sh
          ];
        };

      # TODO commonise with rhine etc.
      systemd.user.services.aw-server = mkHyprSessionService {
        serviceConfig = {
          ExecStart = lib.getExe pkgs.aw-server-rust;
        };
      };

      systemd.user.services.aw-wayland = mkHyprSessionService {
        serviceConfig = {
          ExecStart = lib.getExe pkgs.aw-watcher-window-wayland;
        };
        after = [ "aw-server.service" ];
        partOf = [ "aw-server.service" ];
      };

      services.desktopManager.gnome.enable = this.tablet;
      environment.gnome.excludePackages = with pkgs; [
        orca
      ];

      hardware.brillo.enable = true;

      environment.systemPackages = lib.mkMerge [
        (with pkgs; [
          brightnessctl
          rofi
          wev
        ])
        (lib.mkIf this.tablet (
          with pkgs;
          [
            styluslabs-write
          ]
        ))
        (lib.mkIf this.hypr.enable (
          with pkgs;
          [
            hyprsunset
          ]
        ))
      ];

      services.dbus.enable = true;

      services.gnome.gnome-keyring.enable = true;
      services.gnome.gcr-ssh-agent.enable = false; # No, I don't want your ssh-agent
      nixpkgs.overlays = [
        (final: prev: {
          # As is tradition, gnome-keyring is annoying and the only
          # upstream-intended method of starting it is explicitly gated to only
          # work in GNOME, MATE and Unity. Starting it through other means is
          # extremely annoying due to the PAM integration and whatnot. This
          # allows it to work in any desktop.
          gnome-keyring = final.runCommand "gnome-keyring-all-desktops" { } ''
            cp -rs ${prev.gnome-keyring} $out
            for file in $out/etc/xdg/autostart/*.desktop ; do
              chmod +w $(dirname $file)
              cp --remove-destination "$(readlink "$file")" "$file"
              sed -i '/OnlyShowIn/d' "$file"
            done
          '';
        })
      ];

      services.logind.settings.Login = {
        HandlePowerKey = "suspend";
        HandleLidSwitch = "suspend";
      };

      xdg.portal = {
        enable = true;
        # Hyprland doesn't like wlr being present
        wlr.enable = if this.hypr.enable then lib.mkForce false else true;
        # GNOME adds xdg-desktop-portal-gtk on its own which causes a collision
        extraPortals = lib.mkIf (!config.services.desktopManager.gnome.enable) [
          # TODO I'd prefer to use `pkgs.xdg-desktop-portal-kde'. This currently
          # causes Firefox to go into a sort of QT compatibility mode which
          # disables my Emacs gtk key-theme however, so not an option
          pkgs.xdg-desktop-portal-gtk
        ];
      };

      services.xserver.xkb.layout = "de";
      services.xserver.xkb.variant = "neo_qwerty";

      services.xserver.autoRepeatDelay = 224;
      services.xserver.autoRepeatInterval = 24;

      services.libinput = {
        touchpad.naturalScrolling = false;
        touchpad.disableWhileTyping = true;
        touchpad.accelProfile = "flat";
        touchpad.middleEmulation = true;
        mouse.accelProfile = "flat";
        mouse.middleEmulation = false;
        enable = true;
      };

      services.xserver.wacom.enable = this.tablet;

      environment.sessionVariables.NIXOS_OZONE_WL = "1";

      services.printing.enable = true;

      programs.ausweisapp.enable = true;
      programs.ausweisapp.openFirewall = true;

      services.dictd.enable = true;
      services.dictd.DBs = with pkgs.dictdDBs; [
        wordnet
        eng2deu
        deu2eng
      ];
      # Do not print every word I look up to the journal
      systemd.services.dictd.serviceConfig.LogLevelMax = "notice";

      programs.appimage.enable = true;
      programs.appimage.binfmt = true;

      programs.kdeconnect.enable = true;

      hardware.keyboard.qmk.enable = true;

      fonts.packages = with pkgs; [
        # My preferred monospace font
        (callPackage ./iosevka { })

        # Japanese fonts
        # Recommended by https://functor.tokyo/blog/2018-10-01-japanese-on-nixos
        carlito
        dejavu_fonts
        ipafont
        kochi-substitute
        source-code-pro
        ttf_bitstream_vera

        # For icons and such
        font-awesome
      ];
      fonts.fontconfig.defaultFonts = {
        monospace = [
          "Source Code Pro"
          "IPAGothic"
        ];
        sansSerif = [
          "DejaVu Sans"
          "IPAPGothic"
        ];
        serif = [
          "DejaVu Serif"
          "IPAPMincho"
        ];
      };

      environment.etc."wallpaper/lockscreen.svg".source = pkgs.fetchurl {
        url = "https://raw.githubusercontent.com/NixOS/nixos-artwork/f07707cecfd89bc1459d5dad76a3a4c5315efba1/wallpapers/nix-wallpaper-nineish-dark-gray.svg";
        hash = "sha256-Pul1zS78O0e4IkZL9lwgPwd+3vPlwvUlt/HbGj5fi7k=";
      };

      programs.direnv.enable = true;

      programs.localsend.enable = true;
      programs.localsend.openFirewall = true;

      # Much faster and simpler to manage than wpa_supplicant
      networking.wireless.iwd.enable = true;

      systemd.network.enable = true;
      systemd.network.networks."10-client" = {
        # The network this device connects to as a "client".
        matchConfig = {
          Type = [
            "ether"
            "wlan"
            "bluetooth"
          ];
        };
        networkConfig = {
          DHCP = true;
        };
      };
      networking.useDHCP = false; # I have it enabled explicitly in networkd
      systemd.network.wait-online.anyInterface = true; # wait on any interface to be online rather than all

      # Connect to a Bluetooth PAN as provided by e.g. Android's "Bluetooth
      # tethering". Takes the BT device name as the template argument.
      systemd.user.services."bt-pan@" = {
        unitConfig.Description = "Bluetooth Personal Area Network device: %i";
        serviceConfig = {
          ExecStart = "${lib.getExe' pkgs.bluez-tools "bt-network"} --connect %i nap";
          Slice = "session.slice";
        };
      };

      services.emacs.enable = true;
      # Emacs likes to get itself stuck waiting on user input or some shit on the
      # rather explicit (kill-emacs) command. Let's not tolerate that.
      systemd.user.services.emacs.serviceConfig.TimeoutStopSec = "5s";

      # No friggin 600MB mbrola!
      services.speechd.enable = lib.mkForce false;

      # https://github.com/flatpak/xdg-desktop-portal-gtk/pull/504
      systemd.user.services.xdg-desktop-portal-gtk = {
        overrideStrategy = "asDropin";
        serviceConfig.Slice = "session.slice";
      };
      # The upstream unit would /really/ like to bind to the graphical session
      # which causes dep cycles.. Just make my own unit with blackjack and
      # hookers ig.
      systemd.user.services.dunst = mkHyprSessionService {
        serviceConfig = {
          Type = "dbus";
          BusName = "org.freedesktop.Notifications";
          ExecStart = lib.getExe pkgs.dunst;
          ExecReload = "${lib.getExe pkgs.dunst} reload";
        };
      };
      # The upstream units wants to be /after/ graphical-session causing a
      # cycle. I can't be bothered..
      systemd.user.services.hyprsunset = lib.mkIf this.hypr.enable (mkHyprSessionService {
        script = "${lib.getExe pkgs.hyprsunset} | grep -v '^\\[TRACE\\]'";
      });
      # https://gitlab.gnome.org/GNOME/dconf/-/issues/87
      systemd.user.services.dconf = {
        overrideStrategy = "asDropin";
        serviceConfig.Slice = "session.slice";
      };

      # Makes Docker socket activated, only starting it after I use it once
      systemd.services.docker = lib.mkIf config.virtualisation.docker.enable {
        wantedBy = lib.mkForce [ ];
      };

      # Fuck autostarts.
      systemd.user.generators.systemd-xdg-autostart-generator = "/dev/null";

      custom.replication.replications.Users = {
        enable = true;
        path = "atemu";
        exclude = [
          ".cache"
          ".local/share/Steam"
          ".local/share/Trash"

          # Large repos whose state I don't care about
          "Repos/linux"
          "Repos/android_frameworks_base"
          "Repos/Proton"
          "Repos/organicmaps"
          "Repos/taler"
          "Repos/emacs-ng"
          "Repos/firefox"

          "Projects/robotnix/avd"
          ".gradle"
          ".emacs.d/.cache"
          ".emacs.d/eln-cache"
          ".cargo"
          ".npm"
          "go"
        ];
      };
    }
  );
}
