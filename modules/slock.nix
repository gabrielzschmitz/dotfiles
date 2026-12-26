{ inputs, ... }:

{
  flake.modules.nixos.slock = { pkgs, ... }: {
    environment.systemPackages = [
      pkgs.xautolock
      inputs.slock.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];

    security.wrappers.slock = {
      source = "${inputs.slock.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/slock";
      owner = "root";
      group = "root";
      setuid = true;
    };
  };
}
