{
  lib,
  config,
  pkgs,
  ...
}:

let
  this = config.custom.hedgedoc;
in

{
  options.custom.hedgedoc = {
    enable = lib.mkEnableOption "my custom hedgedoc";
  };

  config = lib.mkIf this.enable {
    services.hedgedoc.enable = true;
    services.hedgedoc.package = pkgs.hedgedoc.overrideAttrs (
      {
        postPatch ? "",
        ...
      }:
      {
        # No way to turn this off. The whitelist only lets you disable it
        # selectively. Why tf would anyone want this in the first place‽ Fuck off.
        postPatch = postPatch + ''
          substituteInPlace public/js/extra.js \
            --replace 'export function rewriteExternalLinks (view) {' 'export function rewriteExternalLinks (view) { return'
        '';
      }
    );

    services.hedgedoc.settings = {
      inherit (config.custom.virtualHosts.hedgedoc) domain;

      # Required to use HTTPS through reverse proxy
      protocolUseSSL = true;

      # Allow creation of any custom hedgedoc URL
      allowFreeURL = true;

      # Don't need it.
      allowGravatar = false;
    };

    custom.virtualHosts.hedgedoc = {
      localPort = config.services.hedgedoc.settings.port;
    };
  };
}
