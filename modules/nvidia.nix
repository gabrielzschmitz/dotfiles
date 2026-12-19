{ ... }:

{
  flake.modules.nixos.nvidia = { lib, pkgs, ... }: {
    hardware.graphics.enable = true;
    hardware.graphics.extraPackages = [ pkgs.nvidia-vaapi-driver ];

    hardware.nvidia = {
      # Open kernel modules are required for Blackwell GPUs (RTX 50 series).
      open = true;

      modesetting.enable = true;
      nvidiaSettings = true;
      powerManagement.enable = true;

      # The full composition pipeline copies every frame instead of letting the
      # display scan it out directly. ricom already composites, so this only
      # adds a frame of input latency on HDMI-0.
      forceFullCompositionPipeline = false;

      # The laptop MUX is set to the discrete GPU, so both the internal panel
      # and HDMI-0 are driven directly by NVIDIA. No PRIME sync: that path
      # copies every frame from NVIDIA to the Intel iGPU and adds latency.

      # nvidia-powerd arbitrates CPU/GPU power so the GPU can go above its
      # 70 W base limit (max 115 W). Without it games stay power-capped.
      dynamicBoost.enable = true;
    };

    # The 620 series NVIDIA X driver dlopens libnvidia-allocator.so.1 for
    # PRIME. Keep the driver path in the display-manager environment for the
    # nvidia-optimus boot entry; Ly only re-exports that environment into X.
    systemd.services.display-manager.environment.LD_LIBRARY_PATH = "/run/opengl-driver/lib";

    services.xserver.videoDrivers = [ "nvidia" ];

    environment.systemPackages = [
      pkgs.nvtop
    ];

    # Alternate boot entry for keeping the desktop on the Intel iGPU and
    # offloading rendering to the discrete GPU on demand. Limine lists it
    # under every generation, so each rebuild updates it too.
    specialisation."nvidia-optimus".configuration = {
      # The NVIDIA module adds the Intel iGPU modesetting device automatically
      # whenever PRIME offload is enabled. Listing "modesetting" here as well
      # creates a duplicate modesetting screen and makes Xorg fail with
      # "modeset(G0): Failed to create pixmap".
      services.xserver.videoDrivers = lib.mkForce [ "nvidia" ];

      hardware.nvidia.prime = {
        offload = {
          enable = lib.mkForce true;
          enableOffloadCmd = lib.mkForce true;
        };

        # Disable display sync; rendering is offloaded on demand instead.
        sync.enable = lib.mkForce false;

        # IMPORTANT: Keep the actual GPU bus IDs.
        # Do not clear these!
        intelBusId = lib.mkForce "PCI:0@0:2:0";
        nvidiaBusId = lib.mkForce "PCI:1@0:0:0";
      };

      # In PRIME-offload mode the internal panel stays on the Intel iGPU and
      # the external port is driven through reverse PRIME, so X exposes it
      # under different output names than in the default discrete-GPU mode.
      my.display = {
        framebuffer = lib.mkForce null;

        outputs = lib.mkForce [
          {
            name = "HDMI-1-0";
            mode = "1920x1080";
            rate = "239.96";
            rotation = "inverted";
            position = "0x0";
            primary = true;
            external = true;
          }
          {
            name = "eDP-1";
            mode = "2560x1600";
            rate = "240";
            rotation = "normal";
            position = "1920x0";
            scale = "0.675x0.675";
          }
        ];

        fallbackFramebuffer = lib.mkForce "1728x1080";
        fallbackOutputs = lib.mkForce [
          {
            name = "eDP-1";
            mode = "2560x1600";
            rate = "240";
            rotation = "normal";
            position = "0x0";
            scale = "0.675x0.675";
            primary = true;
          }
        ];
      };
    };
  };
}
