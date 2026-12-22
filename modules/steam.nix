{ ... }:

{
  flake.modules.nixos.steam =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      programs.steam = {
        enable = true;

        extraCompatPackages = [
          pkgs.proton-ge-bin
        ];

        # Steam and its games inherit the PRIME offload variables,
        # so they render on the NVIDIA GPU while the desktop stays on
        # the Intel iGPU in the nvidia-optimus specialisation. In the
        # default discrete-GPU mode, offload is disabled and Steam uses
        # the primary GPU.
        package = pkgs.steam.override {
          extraArgs = "-cef-disable-gpu";

          extraEnv = lib.optionalAttrs config.hardware.nvidia.prime.offload.enable {
            __NV_PRIME_RENDER_OFFLOAD = "1";
            __NV_PRIME_RENDER_OFFLOAD_PROVIDER = "NVIDIA-G0";
            __GLX_VENDOR_LIBRARY_NAME = "nvidia";
            __VK_LAYER_NV_optimus = "NVIDIA_only";
          };
        };
      };

      programs.gamescope.enable = true;
      programs.gamemode.enable = true;

      environment.systemPackages = [ pkgs.mangohud ];

      # ricom only unredirects windows that cover the whole X screen. With two
      # monitors the screen is 3648x1080, so a fullscreen game on one output
      # is never unredirected and every frame goes through the compositor.
      # GameMode already wraps CS2, so stop ricom while a game runs.
      # GameMode 1.8 pins the game to the P-cores only (0-7 here) when it
      # detects a hybrid CPU. That leaves the 16 E-cores unused and caps CS2
      # to 8 CPUs even after the BIOS core restore. Keep the full CPU visible.
      programs.gamemode.settings.general.pin_cores = false;

      programs.gamemode.settings.custom = {
        start = "${pkgs.procps}/bin/pkill ricom";
        end = "${pkgs.ricom}/bin/ricom --config $HOME/.config/ricom/ricom.toml";
      };
    };
}
