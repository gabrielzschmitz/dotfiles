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
          original_args=("$@")

          # Keep help/version behavior unchanged.
          for arg in "$@"; do
            case "$arg" in
              -h|--help|-v|--version)
                exec "$raw_maim" "''${original_args[@]}"
                ;;
            esac
          done

          selected=0
          has_parent=0
          explicit_window=0
          window_index=-1
          window_value=
          slop_args=()
          maim_args=()
          while (($#)); do
            case "$1" in
              -s|--select)
                selected=1
                shift
                ;;
              -i|--window)
                explicit_window=1
                window_index=''${#maim_args[@]}+1
                maim_args+=("$1")
                shift
                if (($#)); then
                  window_value="$1"
                  maim_args+=("$1")
                  shift
                fi
                ;;
              --window=*)
                explicit_window=1
                window_index=''${#maim_args[@]}
                window_value="''${1#*=}"
                maim_args+=("$1")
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

          if ((explicit_window && selected)); then
            exec "$raw_maim" "''${original_args[@]}"
          fi
          if ((explicit_window)); then
            current_target=$(ricomctl capture-target 2>/dev/null) || current_target=
            if [[ -z "$window_value" ]]; then
              if [[ "''${maim_args[window_index]}" == --window=* ]]; then
                unset "maim_args[$window_index]"
              else
                unset "maim_args[$((window_index - 1))]" "maim_args[$window_index]"
              fi
              explicit_window=0
            elif [[ "$window_value" != "$current_target" ]]; then
              exec "$raw_maim" "''${maim_args[@]}"
            fi
          fi

          if ricomctl capture begin 2>/dev/null; then
            trap 'ricomctl capture end >/dev/null 2>&1 || true' EXIT
            trap 'exit 130' INT
            trap 'exit 143' TERM
          fi
          if ((explicit_window)); then
            target=$(ricomctl capture-target 2>/dev/null) || target=
            if [[ -n "$target" ]]; then
              if [[ "''${maim_args[window_index]}" == --window=* ]]; then
                maim_args[window_index]="--window=$target"
              else
                maim_args[window_index]="$target"
              fi
            fi
          fi

          if ((selected)); then
            if ((has_parent)); then
              "$raw_maim" --select "''${maim_args[@]}"
              exit $?
            fi
            geometry=$(slop "''${slop_args[@]}" -f '%g') || exit $?
            target=$(ricomctl capture-target 2>/dev/null) || target=
            if [[ -n "$target" ]]; then
              "$raw_maim" "''${maim_args[@]}" --window "$target" --parent root --geometry "$geometry"
            else
              "$raw_maim" "''${maim_args[@]}" --geometry "$geometry"
            fi
            exit $?
          fi

          if ((explicit_window)); then
            "$raw_maim" "''${maim_args[@]}"
            exit $?
          fi
          target=$(ricomctl capture-target 2>/dev/null) || target=
          if [[ -n "$target" ]]; then
            "$raw_maim" "''${maim_args[@]}" --window "$target"
          else
            "$raw_maim" "''${maim_args[@]}"
          fi
          exit $?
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
