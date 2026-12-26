{ inputs, ... }:

{
  flake.modules.nixos.slock = { pkgs, ... }: {
    environment.systemPackages = [
      pkgs.xautolock
      inputs.slock.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
  };
}
