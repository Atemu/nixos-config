{
  config,
  lib,
  pkgs,
  ...
}:

let
  this = config.custom.dnscrypt;
  dnscrypt-proxy =
    if lib.versionAtLeast lib.trivial.release "25.11" then "dnscrypt-proxy" else "dnscrypt-proxy2";
in

{
  options.custom.dnscrypt = {
    enable = lib.mkEnableOption "my custom dnscrypt-proxy config";

    passthru = lib.mkOption {
      description = "options to pass through to the regular services.${dnscrypt-proxy}";
      default = { };
    };
  };

  config = lib.mkIf this.enable {
    services.${dnscrypt-proxy} = (
      lib.recursiveUpdate {
        enable = true;

        settings = {
          listen_addresses = [ "0.0.0.0:53" ];
          ipv6_servers = true;
          require_dnssec = true;
          require_nolog = true;
          require_nofilter = true;

          cache = false;
        };

        configFile =
          pkgs.runCommand "dnscrypt-proxy.toml"
            {
              json = builtins.toJSON config.services.${dnscrypt-proxy}.settings;
              passAsFile = [ "json" ];
            }
            ''
              ${pkgs.remarshal}/bin/toml2json ${pkgs.${dnscrypt-proxy}.src}/dnscrypt-proxy/example-dnscrypt-proxy.toml > example.json
              ${pkgs.jq}/bin/jq --slurp add example.json $jsonPath > config.json # merges the two
              ${pkgs.remarshal}/bin/json2toml < config.json > $out
            '';
      } this.passthru
    );
 };
}
