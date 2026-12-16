{ lib, ... }:

{
  flake.modules.nixos.howdy =
    { config, pkgs, ... }:
    {
      options.my.howdy = {
        devicePath = lib.mkOption {
          type = lib.types.str;
          default = "/dev/v4l/by-id/usb-Quanta_ACER_FHD_User_Facing_01.00.00-video-index0";
          description = "IR camera stream used by Howdy.";
        };

        emitterDevice = lib.mkOption {
          type = lib.types.str;
          default = "video2";
          description = "V4L device name used by linux-enable-ir-emitter.";
        };

        darkThreshold = lib.mkOption {
          type = lib.types.int;
          default = 100;
          description = "Howdy dark frame threshold (higher = accept darker IR frames).";
        };
      };

      config = {
        services.howdy = {
          enable = true;
          control = "sufficient";

          settings = {
            video = {
              device_path = config.my.howdy.devicePath;
              dark_threshold = config.my.howdy.darkThreshold;
            };

            snapshots = {
              save_failed = false;
              save_successful = false;
            };
          };
        };

        services.linux-enable-ir-emitter = {
          enable = true;
          device = config.my.howdy.emitterDevice;
        };

        environment.systemPackages = [ pkgs.v4l-utils ];

        # Do not add Howdy to every PAM service. Keep the password fallback.
        security.pam.howdy.enable = false;

        security.pam.services = {
          login.howdy = {
            enable = true;
            control = "sufficient";
          };

          su.howdy = {
            enable = true;
            control = "sufficient";
          };

          sudo.howdy = {
            enable = true;
            control = "sufficient";
          };
        };
      };
    };
}
