{
  ida,
  binja,
  pkgs,
  lib,
  minimal,
  ...
}:
{
  # GUI Apps
  imports = [
    ./firefox.nix
    ./vesktop.nix
  ]
  ++ (lib.optionals (!minimal) [
    ./prismlauncher.nix
    ./spotify.nix
    ./warp.nix
  ]);

  atlas.binaryninja.enable = true;

  home.packages = lib.optionals (!minimal) (
    with pkgs;
    [
      binja
      steam
      teams-for-linux
      retroarch-free
      (callPackage ../../../../pkgs/packetTracer.nix { })
      mysql-workbench
      mattermost-desktop
      maltego
      # ida
      geogebra6
      dbeaver-bin
      burpsuite
    ]
  );
}
