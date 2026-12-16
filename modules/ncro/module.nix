{
  config,
  lib,
  selectNixfile,
  ...
}:

let
  this = config.custom.ncro;
  ncro = selectNixfile "ncro";
in
{
  imports = [
    (ncro + /nix/module.nix)
  ];
  options.custom.ncro = {
    enable = lib.mkEnableOption "ncro";
    port = lib.mkOption {
      default = 28259;
    };

    p2p-cache = {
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

        # TODO have other SOTERIA cache as upstream
        # upstreams = [
        # ];
      };
    };

    nix.settings.substituters = [ "http://ncro.localhost:${toString this.port}" ];
    # handled by ncro
    nix.settings.stalled-download-timeout = 9999999;
    # FUCK OFFFFFFF. WHY TF WOULD YOU /PERSISTENTLY/ CACHE 404s FOR LIKE 1h‽‽‽
    nix.settings.narinfo-cache-negative-ttl = 0;


    # TODO guard behind enable
    services.harmonia.cache.enable = true;
    services.harmonia.cache.settings = {
      bind = "[::]:${toString this.p2p-cache.port}";
    };
    # Advertise harmonia's "nix-serve" via avahi so ncro can discover it
    environment.etc."avahi/services/nix-serve.service".text = ''
      <?xml version="1.0" standalone='no'?>
      <!DOCTYPE service-group SYSTEM "avahi-service.dtd">
      <service-group>
        <name replace-wildcards="yes">nix-serve on %h</name>
        <service>
          <type>_nix-serve._tcp</type>
          <port>${toString this.p2p-cache.port}</port>
        </service>
      </service-group>
    '';
    networking.firewall.allowedTCPPorts = [ this.p2p-cache.port ];
  };
}
