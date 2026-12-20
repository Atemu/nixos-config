{
  lib,
  config,
  pkgs,
  ...
}:

let
  this = config.custom.overlays;
in

{
  options.custom.overlays = {
    enable = lib.mkEnableOption "my custom overlays";
  };

  config.nixpkgs.overlays = lib.mkIf this.enable [
    (final: prev: {
      colmena = prev.colmena.overrideAttrs (
        {
          postPatch ? "",
          ...
        }:
        {
          postPatch =
            postPatch
            # https://github.com/zhaofengli/colmena/pull/268/
            + (lib.optionalString (lib.versionOlder lib.trivial.release "26.11") ''
              substituteInPlace src/command/repl.rs \
                --replace-fail "--experimental-features" "--extra-experimental-features"
            '')
            + ''
              # Use nix3/ssh-ng for copies..
              substituteInPlace src/nix/host/ssh.rs \
                --replace-fail "use_nix3_copy: false," "use_nix3_copy: true,"
            '';
        }
      );

      jetbrains =
        let
          mkUnset =
            pkg:
            pkg.overrideAttrs (old: {
              postFixup = old.postFixup or "" + ''
                # Needed for enter nix shell plugin to change the IDE's env fully
                wrapProgram $out/bin/${pkg.meta.mainProgram} --unset DESKTOP_STARTUP_ID
              '';
            });
          isJBIDE = pkg: lib.isDerivation pkg && !lib.hasPrefix "jetbrains-jdk" pkg.name;
        in
        lib.mapAttrs (n: v: if isJBIDE v then mkUnset v else v) prev.jetbrains;

      networkmanager-openconnect = final.empty // {
        networkManagerPlugin = "openconnect";
      };

      # Pulls in texliveMedium into the build closure for docs that I don't care
      # about. It wasn't cached for some reason and I was suddenly pulling in
      # texlive. It and qmk which depends on it are quick builds, so just always
      # build without docs so that this never happens.
      avrdude = prev.avrdude.override { docSupport = false; };

      mbrola = final.empty;

      i3bar-river = prev.i3bar-river.overrideAttrs (
        {
          patches ? [ ],
          ...
        }:
        {
          patches = patches ++ [
            (final.fetchpatch {
              url = "https://github.com/MaxVerevkin/i3bar-river/commit/4e5eea31984982b0bdd6553790f9a574abc0577d.patch";
              hash = "sha256-Cv/zeIrW4RptvwNtDEv6x+TFHjEeXl2l7mVpOtCsHsE=";
            })
          ];
        }
      );

      ttf-bitstream-vera =
        if lib.versionAtLeast lib.trivial.release "26.11" then
          prev.ttf-bitstream-vera
        else
          prev.ttf_bitstream_vera;

      xwayland-satellite = prev.xwayland-satellite.overrideAttrs (
        {
          patches ? [ ],
          ...
        }:
        {
          patches = patches ++ [
            # Blurry fonts at the odd fractional scales I tend to use
            # https://github.com/Supreeeme/xwayland-satellite/issues/479
            # https://github.com/Supreeeme/xwayland-satellite/pull/540
            (final.fetchpatch {
              url = "https://github.com/Supreeeme/xwayland-satellite/compare/43e91dc6be074d1a88583082b2fcb0829ac36c16..ee6630bcc468b0ef385fa9bef1c6f3733faa2fd3.patch";
              hash = "sha256-nREcxl5gGfLJIJMQnxH7oF7/Ikw5N+pjvg5+KBjNYtM=";
            })
          ];
        }
      );
    })
  ];
}
