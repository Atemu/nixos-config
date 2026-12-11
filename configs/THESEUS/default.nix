{ pkgs, ... }:

{
  imports = [
    ../../common.nix
    ../../hardware/FW16.nix
  ];

  networking.hostName = "THESEUS";

  custom.secretPassword = true;

  custom.desktop.enable = true;
  custom.desktop.hypr.enable = true;
  custom.desktop.river.rhine.enable = true;

  services.harmonia.cache.enable = true;
  # Advertise nix-serve via avahi so ncro can discover it via mDNS.
  environment.etc."avahi/services/nix-serve.service".text = ''
    <?xml version="1.0" standalone='no'?>
    <!DOCTYPE service-group SYSTEM "avahi-service.dtd">
    <service-group>
      <name replace-wildcards="yes">nix-serve on %h</name>
      <service>
        <type>_nix-serve._tcp</type>
        <port>5000</port>
      </service>
    </service-group>
  '';

  boot.initrd.systemd.enable = true;

  custom.dnscrypt.enable = true;

  environment.systemPackages = with pkgs; [
    img2pdf # TODO module
    orca-slicer
    prusa-slicer # kept for compat with the old files
  ];

  hardware.sane.enable = true;
  hardware.sane.extraBackends = [ pkgs.sane-airscan ];

  custom.bootloader.choice = "systemd-boot";

  custom.luks.autoDevices = 1;

  custom.fs.enable = true;
  custom.fs.btrfs.enable = true;
  custom.fs.btrfs.newLayout = true;

  custom.replication.enable = true;
  custom.replication.replications.Root = {
    enable = true;
    exclude = [
      # Don't care about container storage on this host
      "var/lib/docker"
      "var/lib/containers"
      # Only for test purposes
      "var/lib/immich"
      "var/lib/postgresql"

      "var/lib/systemd/coredump"
      "var/lib/borg"

      # TODO separate volume
      "Volumes/Games"

      "var/cache"
      "var/tmp"
    ];
  };

  # Device name must be provided by hardware config for now
  custom.swap.devices.primary.enable = true;

  custom.captive-browser.enable = true;

  system.stateVersion = "24.11";
}
