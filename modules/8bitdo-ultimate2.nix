{ ... }:

{
  flake.modules.nixos.ultimate2 =
    { pkgs, ... }:
    {
      services.udev.packages = [ pkgs.ultimate2 ];

      environment.systemPackages = [ pkgs.ultimate2 ];

      # Ultimate 2.4G on X: keep pad read so receiver does not power it off.
      systemd.user.services.ultimate2-keepalive = {
        description = "8BitDo Ultimate 2.4G keepalive (X mode)";
        serviceConfig = {
          ExecStart = "${pkgs.ultimate2}/bin/u2ctl keepalive";
          Restart = "on-failure";
          RestartSec = 5;
        };
        wantedBy = [ "default.target" ];
      };
    };
}
