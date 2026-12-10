{
  pkgs,
  lib,
  config,
  ...
}:
{
  boot.initrd.systemd.services.impermanence-setup = {
    # The script needs to run to completion before this service is done
    serviceConfig.Type = "oneshot";
    # This service is required for boot to succeed
    requiredBy = [ "initrd.target" ];
    # Should complete before any file systems are mounted
    before = [ "sysroot.mount" ];

    # TODO: are these the right services?
    after = [
      "initrd-root-device.target"
      # Allow hibernation to resume before trying to alter any data
      "local-fs-pre.target"
    ];

    description = "Set up new root";

    script =
      let
        subvol = "/persistent/old_roots";
        disk = config.fileSystems.${subvol}.device;

        # TODO: this is really ugly
        tz = lib.removeSuffix "\n" (
          builtins.readFile (
            pkgs.runCommandLocal "posix-tz" { } ''
              tail -n 1 ${pkgs.tzdata}/share/zoneinfo/${config.time.timeZone} > $out
            ''
          )
        );
      in
      # bash
      ''
        mkdir /btrfs_tmp
        export PATH="/bin:$PATH"

        mount -t btrfs -o subvol=${subvol} ${disk} /btrfs_tmp

        # Exclude the mounted parent directory and the current symlink.
        while IFS= read -r -d "" old_root; do
            btrfs subvolume delete --recursive "$old_root"
        done < <(find /btrfs_tmp/ -mindepth 1 -maxdepth 1 -type d -mtime +30 -print0)

        timestamp=$(TZ="${tz}" date "+%Y-%m-%d_%H:%M:%S")
        new_root="/btrfs_tmp/$timestamp"

        btrfs subvolume create "$new_root"
        btrfs subvolume set-default "$new_root"

        ln -sfn "$timestamp" /btrfs_tmp/current

        umount /btrfs_tmp
      '';
  };
}
