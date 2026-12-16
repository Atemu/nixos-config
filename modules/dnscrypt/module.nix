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

        # The default lb of wp2 appears to take the faster of two random servers
        # from the entire list‽ On a long list with many slow servers, it's
        # quite likely to hit two bad servers. How about no. Let's just take the
        # first two.
        lb_strategy = "p2";
        lb_estimator = true;

        cache = false;
      };

      upstreamDefaults = true; # default
    };

    # Conflicts
    services.resolved.enable = false;
  };
}
