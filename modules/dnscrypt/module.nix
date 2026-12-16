{
  config,
  lib,
  ...
}:

let
  this = config.custom.dnscrypt;
in

{
  options.custom.dnscrypt = {
    enable = lib.mkEnableOption "my custom dnscrypt-proxy config";
  };

  config = lib.mkIf this.enable {
    services.dnscrypt-proxy = {
      enable = true;

      settings = {
        listen_addresses = [ "0.0.0.0:53" ];
        ipv6_servers = true;
        require_dnssec = true;
        require_nolog = true;
        require_nofilter = true;

        cache = false;
      };

      upstreamDefaults = true; # default
    };

    # Conflicts
    services.resolved.enable = false;
  };
}
