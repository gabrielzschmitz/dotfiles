{ ... }:

{
  flake.modules.nixos.docker = {
    virtualisation.docker.enable = true;
  };

  flake.modules.homeManager.docker =
    { pkgs, ... }:
    let
      # nixos-unstable still pins Haskell bounds that reject the GHC 9.12
      # libraries. Remove them until the upstream jailbreaks reach the channel.
      haskellPackages = pkgs.haskellPackages.override {
        overrides = _: previous: {
          spdx = pkgs.haskell.lib.doJailbreak previous.spdx;
          language-docker = pkgs.haskell.lib.doJailbreak previous.language-docker;
        };
      };
    in
    {
      home.packages = with pkgs; [
        docker
        docker-compose
        lazydocker
        dive
        (haskell.lib.justStaticExecutables haskellPackages.hadolint)
      ];

      home.sessionVariables = {
        DOCKER_CONFIG = "$XDG_CONFIG_HOME/docker";
      };
    };
}
