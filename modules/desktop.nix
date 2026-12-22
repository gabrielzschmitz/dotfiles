{ lib, ... }:

{
  flake.modules.nixos.desktop =
    { config, ... }:
    {
      options.my.wallpaper = lib.mkOption {
        type = lib.types.str;
        default = "$HOME/pic/wall/lakebachalpsee.jpg";
        description = "Wallpaper path set by xwallpaper when the X session starts.";
      };

      config = {
        programs.dconf.enable = true;

        # Pointing devices: no pointer acceleration, and do not move the
        # cursor while typing on the internal keyboard.
        services.libinput = {
          enable = true;

          mouse = {
            accelProfile = "flat";
            accelSpeed = "0";
          };

          touchpad.disableWhileTyping = true;
        };
      };
    };

  flake.modules.homeManager.desktop =
    { config, pkgs, ... }:
    {
      home.packages = with pkgs; [
        # System
        pamixer
        pavucontrol
        brightnessctl
        maim
        slop
        arandr

        # File-related
        nsxiv
        mpv

        # Creative
        inkscape
        audacity

        # General
        fluxer
        discord
        signal-desktop
        nextcloud-client
        tor-browser
        ungoogled-chromium
        qalculate-gtk
        butterfly
      ];

      home.activation.configureInkscapePreferences = config.lib.dag.entryAfter [ "writeBoundary" ] ''
        mkdir -p "$HOME/.local/share/themes"
        if [ ! -e "$HOME/.local/share/themes/OneDarkTheme" ] || [ -L "$HOME/.local/share/themes/OneDarkTheme" ]; then
          ln -sfn ${pkgs.one-dark-gtk}/share/themes/OneDarkTheme "$HOME/.local/share/themes/OneDarkTheme"
        fi

        mkdir -p "$HOME/.local/share/gtksourceview-4/styles"
        ${pkgs.gnused}/bin/sed 's/id="inkscape-dark"/id="inkscape-dark-fixed"/' \
          ${pkgs.inkscape}/share/inkscape/ui/syntax-themes/syntax-theme-dark.xml \
          > "$HOME/.local/share/gtksourceview-4/styles/inkscape-dark-fixed.xml"

        ${pkgs.python3}/bin/python3 - "$HOME/.config/inkscape/preferences.xml" <<'PY'
        import os
        import sys
        import xml.etree.ElementTree as ET

        path = sys.argv[1]
        if os.path.exists(path):
            tree = ET.parse(path)
            root = tree.getroot()
        else:
            root = ET.Element("inkscape", version="1")
            tree = ET.ElementTree(root)

        theme = root.find("./group[@id='theme']")
        if theme is None:
            theme = ET.SubElement(root, "group", id="theme")

        theme.attrib.update({
            "defaultGtkTheme": "OneDarkTheme",
            "defaultIconTheme": "OneDarkIcons",
            "gtkTheme": "",
            "iconTheme": "",
            "defaultPreferDarkTheme": "0",
            "preferDarkTheme": "0",
            "darkTheme": "0",
            "symbolicIcons": "1",
            "symbolicDefaultBaseColors": "0",
            "symbolicDefaultHighColors": "0",
            "fontscale": "100",
            "contrast": "10.0",
            "syntax-color-theme": "inkscape-dark-fixed",
        })
        icons = theme.find("./group[@id='OneDarkIcons']")
        if icons is None:
            icons = ET.SubElement(theme, "group", id="OneDarkIcons")
        icons.set("symbolicBaseColor", "4294967295")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        tree.write(path, encoding="UTF-8", xml_declaration=True)
        PY
      '';

      home.activation.copyWall = config.lib.dag.entryAfter [ "writeBoundary" ] ''
        mkdir -p "$HOME/pic/wall"
        cp -rf --no-preserve=mode ${../wall}/. "$HOME/pic/wall/"
      '';
    };
}
