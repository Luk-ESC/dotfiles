{ minimal, pkgs, ... }:
{
  services.howdy = {
    enable = !minimal;
    control = "sufficient";

    package = pkgs.howdy.overrideAttrs {
      src = pkgs.fetchFromGitHub {
        owner = "Luk-ESC";
        repo = "howdy";
        rev = "d3ab99382f88f043d15f15c1450ab69433892a1c";
        hash = "sha256-Xd/uScMnX1GMwLD5GYSbE2CwEtzrhwHocsv0ESKV8IM=";
      };
    };

    # The HP Wide Vision camera exposes its IR stream on video2.
    settings.video = {
      device_path = "/dev/video2";

      # This camera only keeps its IR emitter active while the RGB stream is
      # also open. The patched recorder opens it only during authentication.
      companion_device_path = "/dev/video0";
    };
  };

  security.pam = {
    howdy.enable = false;
    services = {
      sudo.howdy.enable = !minimal;
      su.howdy.enable = !minimal;
    };
  };
}
