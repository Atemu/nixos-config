{
  config,
  lib,
  ncro,
}:

let
  this = config.custom.ncro;
in
{
  imports = [
    ncro.nixosModules.default
  ];
  options.custom.ncro = {
    enable = lib.mkEnableOption "ncro";
    port = lib.mkOption {
      default = 28259;
    };

    discovery.p2p-cache = {
      enable = lib.mkEnableOption "harmonia for p2p caching" // lib.mkOption { default = true; };
      port = lib.mkOption {
        default = 28275;
      };
    };
  };

  config = lib.mkIf this.enable {
    services.ncro = {
      enable = true;
      port = this.port;
      openFirewall = true;
      settings = {
        # Would log json otherwise
        logging.format = "text";
        # Redundant
        logging.timestamps = false;

        # Too verbose by default
        # logging.level = "debug,mdns_sd=warn";

        # Remember negatives for very short time periods only. This would
        # remember negatives for output paths that cannot be realised locally
        # and thus fail the build rather than e.g. re-trying.
        cache.negative_ttl = "10s";

        discovery = {
          enabled = true;
          discovery_time = "5s";
        };
      };
    };

    nix.settings.substituters = [ "http://ncro.localhost:${this.port}" ];

    services.harmonia.cache.enable = true;
    # Advertise nix-serve via avahi so ncro can discover it via mDNS.
    environment.etc."avahi/services/nix-serve.service".text = ''
      <?xml version="1.0" standalone='no'?>
      <!DOCTYPE service-group SYSTEM "avahi-service.dtd">
      <service-group>
        <name replace-wildcards="yes">nix-serve on %h</name>
        <service>
          <type>_nix-serve._tcp</type>
          <port>${this.discovery.p2p-cache.port}</port>
        </service>
      </service-group>
    '';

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
  };
}
