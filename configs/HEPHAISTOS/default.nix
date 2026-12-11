{ pkgs, ... }:

{
  imports = [
    ../../common.nix

    ./storage.nix

    ../../hardware/B650.nix

    /Users/atemu/Repos/ncro/nix/module.nix
  ];

  services.ncro = {
    enable = true;
    port = 28259;
    openFirewall = true;
    settings = {
      # Listen on all interfaces so other machines can reach the proxy.
      # The default is localhost.
      # server.listen = ":8081";
      # upstreams = [
      # ];
      
      # Too verbose by default
      # logging.level = "debug,mdns_sd=warn";
      logging.format = "text";
      logging.timestamps = false;

      # Remember negatives for very short periods only. This would remember 
      cache.negative_ttl = "10s";

      discovery = {
        enabled = true;
        discovery_time = "5s";
      };
    };
  };

  nix.settings.substituters = [ "http://localhost:28259" ];

  # services.harmonia.cache.enable = true;
  # TODO firewall
  # # services.nix-serve.port = 28275;
  # # Advertise nix-serve via avahi so ncro can discover it via mDNS.
  # environment.etc."avahi/services/nix-serve.service".text = ''
  #   <?xml version="1.0" standalone='no'?>
  #   <!DOCTYPE service-group SYSTEM "avahi-service.dtd">
  #   <service-group>
  #     <name replace-wildcards="yes">nix-serve on %h</name>
  #     <service>
  #       <type>_nix-serve._tcp</type>
  #       <port>5000</port>
  #     </service>
  #   </service-group>
  # '';

  networking.hostName = "HEPHAISTOS";

  custom.desktop.enable = true;
  custom.desktop.hypr.enable = true;

  custom.gaming.enable = true;
  custom.gaming.steam.bindmounts.enable = true;
  custom.gaming.vr.enable = true;
  custom.gaming.vr.steamvr.unprivilegedHighPriorityQueue = true;
  custom.gaming.vr.monado.enable = true;

  boot.kernelPackages = pkgs.linuxPackages_xanmod_latest;

  services.desktopManager.plasma6.enable = true;

  boot.initrd.systemd.enable = true;

  custom.replication.enable = true;

  # Scanner
  # TODO refactor into module
  hardware.sane.enable = true;
  environment.systemPackages = with pkgs; [
    img2pdf
  ];

  custom.dnscrypt.enable = true;

  system.stateVersion = "20.09";
}
