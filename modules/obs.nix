{ self, ... }:

{
  flake.modules.nixos.obs =
    { pkgs, ... }:
    {
      programs.obs-studio = {
        enable = true;
        package = pkgs.obs-studio.override {
          cudaSupport = true;
        };
        plugins = [ ];
      };

      home-manager.users.gabrielzschmitz.imports = [
        self.modules.homeManager.obs
      ];
    };

  flake.modules.homeManager.obs =
    { lib, pkgs, ... }:
    {
      home.activation.obs-studio = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        ${pkgs.python3}/bin/python3 ${./obs-assets/activate.py} \
          ${./obs-assets/assets} \
          "$HOME/.config/obs-studio"
      '';
    };
}
