{ pkgs, ... }:
{
  systemd.services.copyparty = {
    description = "Read-only filesystem browser";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];

    serviceConfig = {
      ExecStart = "${pkgs.copyparty}/bin/copyparty -i 127.0.0.1 -p 5000 -v /::r --hist \${XDG_CACHE_HOME}/copyparty --no-ses --no-dav --no-logues --ui-noacci";
      User = "eschb";
      Group = "users";
      Environment = "XDG_CACHE_HOME=/home/eschb/.cache";
      Restart = "on-failure";
      NoNewPrivileges = true;
      PrivateTmp = true;
    };
  };
}
