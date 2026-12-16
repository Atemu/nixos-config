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

        # Freifunk München are chaos people and therefore unlikely to be
        # motivated in doing something nasty in any way. Perf appears to be
        # quite good too. Alternatives considered:
        # `quad9-doh-ip{6,4}-port443-nofilter-pri`
        server_names = [
          "doh.ffmuc.net-v6"
          "doh.ffmuc.net"
        ];
      };

      upstreamDefaults = true; # default
    };

    # Conflicts
    services.resolved.enable = false;
  };
}
