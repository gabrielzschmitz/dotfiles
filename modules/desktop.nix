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
    let
      maimCapture = pkgs.writeShellApplication {
        name = "maim";
        runtimeInputs = [
          pkgs.ricom
          pkgs.slop
        ];
        text = ''
          raw_maim=${pkgs.maim}/bin/maim

          # Keep explicit window capture and help/version behavior unchanged.
          for arg in "$@"; do
            case "$arg" in
              -h|--help|-v|--version|-i|--window|--window=*)
                exec "$raw_maim" "$@"
                ;;
            esac
          done

          selected=0
          has_parent=0
          slop_args=()
          maim_args=()
          while (($#)); do
            case "$1" in
              -s|--select)
                selected=1
                shift
                ;;
              -w|--parent|-g|--geometry)
                has_parent=1
                maim_args+=("$1")
                shift
                if (($#)); then
                  maim_args+=("$1")
                  shift
                fi
                ;;
              --parent=*|--geometry=*)
                has_parent=1
                maim_args+=("$1")
                shift
                ;;
              -b|--bordersize|-p|--padding|-t|--tolerance|-c|--color|-r|--shader|-n|--nodecorations)
                slop_args+=("$1")
                shift
                if (($#)); then
                  slop_args+=("$1")
                  shift
                fi
                ;;
              -l|--highlight|-k|--nokeyboard|-o|--noopengl|-D|--nodrag)
                slop_args+=("$1")
                shift
                ;;
              -x|--xdisplay)
                slop_args+=("$1" "$2")
                maim_args+=("$1" "$2")
                shift 2
                ;;
              --xdisplay=*)
                slop_args+=("$1")
                maim_args+=("$1")
                shift
                ;;
              -q|--quiet)
                slop_args+=("$1")
                maim_args+=("$1")
                shift
                ;;
              *)
                maim_args+=("$1")
                shift
                ;;
            esac
          done

          if ((selected)); then
            if ((has_parent)); then
              exec "$raw_maim" --select "''${maim_args[@]}"
            fi
            geometry=$(slop "''${slop_args[@]}" -f '%g') || exit $?
            target=$(ricomctl capture-target 2>/dev/null) || target=
            if [[ -n "$target" ]]; then
              exec "$raw_maim" "''${maim_args[@]}" --window "$target" --parent root --geometry "$geometry"
            fi
            exec "$raw_maim" "''${maim_args[@]}" --geometry "$geometry"
          fi

          target=$(ricomctl capture-target 2>/dev/null) || target=
          if [[ -n "$target" ]]; then
            exec "$raw_maim" "''${maim_args[@]}" --window "$target"
          fi
          exec "$raw_maim" "''${maim_args[@]}"
        '';
      };
    in
    {
      home.packages = with pkgs; [
        # System
        pamixer
        pavucontrol
        brightnessctl
        maimCapture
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

      home.file.".local/bin/maim".source = "${maimCapture}/bin/maim";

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
