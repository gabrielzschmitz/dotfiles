{ self, ... }:

{
  flake.modules.nixos.obs =
    { pkgs, ... }:
    {
      programs.obs-studio = {
        enable = true;
        package =
          (pkgs.obs-studio.override {
            cudaSupport = true;
          }).overrideAttrs
            (old: {
              patches = (old.patches or [ ]) ++ [
                (pkgs.writeText "obs-xshm-cursor-bounds.patch" ''
                  --- a/plugins/linux-capture/xshm-input.c
                  +++ b/plugins/linux-capture/xshm-input.c
                  @@ -549,1 +549,3 @@
                  -${"\t"}if (data->show_cursor) {
                  +${"\t"}if (data->show_cursor && data->cursor && data->cursor->x >= 0 &&
                  +${"\t"}    data->cursor->x < data->adj_width && data->cursor->y >= 0 &&
                  +${"\t"}    data->cursor->y < data->adj_height) {
                '')
              ];
            });
        plugins = [ ];
      };

      home-manager.users.gabrielzschmitz.imports = [
        self.modules.homeManager.obs
      ];
    };

  flake.modules.homeManager.obs =
    { lib, pkgs, ... }:
    {
      home.packages = [ pkgs.freefont_ttf ];

      home.activation.obs-studio = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        ${pkgs.python3}/bin/python3 ${./obs-assets/activate.py} \
          ${./obs-assets/assets} \
          ${
            pkgs.runCommand "stream-layout.png"
              {
                nativeBuildInputs = [ pkgs.inkscape ];
                FONTCONFIG_FILE = pkgs.makeFontsConf {
                  fontDirectories = [
                    pkgs.freefont_ttf
                    pkgs.sfmono-nerd-font
                  ];
                };
              }
              ''
                inkscape ${./obs-assets/stream.svg} \
                  --export-filename=$out \
                  --export-width=1920 \
                  --export-height=1080
              ''
          } \
          "$HOME/.config/obs-studio"
      '';
    };
}
