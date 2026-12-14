{ inputs, ... }:

{
  flake.modules.nixos.display =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      dwm = inputs.dwm.packages.${pkgs.stdenv.hostPlatform.system}.default;
      lyTtyPalette = pkgs.writeShellScript "ly-tty-palette" ''
        # Reset the console, then set its default background and foreground.
        printf '\033c\033]P014171C\033]P7ABB2BF' > /dev/tty1
      '';

      outputType = lib.types.submodule {
        options = {
          name = lib.mkOption {
            type = lib.types.str;
            description = "X RandR output name, such as HDMI-1-0 or eDP-1.";
          };

          mode = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "Mode passed to --mode, or null to leave it unchanged.";
          };

          rate = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "Refresh rate passed to --rate, or null to leave it unchanged.";
          };

          rotation = lib.mkOption {
            type = lib.types.enum [
              "normal"
              "left"
              "right"
              "inverted"
            ];
            default = "normal";
            description = "Rotation passed to --rotate.";
          };

          position = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "Absolute position passed to --pos, such as 0x0, or null to let X RandR place the output.";
          };

          scale = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "Scale passed to --scale, such as 1.35x1.35, or null to keep the native scale.";
          };

          primary = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Whether to mark this output as the X RandR primary output.";
          };

          external = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Whether this is an external output. The full layout only applies when it is connected.";
          };
        };
      };

      outputArgs =
        output:
        [
          "--output"
          output.name
        ]
        ++ lib.optionals (output.mode != null) [
          "--mode"
          output.mode
        ]
        ++ lib.optionals (output.rate != null) [
          "--rate"
          output.rate
        ]
        ++ [
          "--rotate"
          output.rotation
        ]
        ++ lib.optionals (output.scale != null) [
          "--scale"
          output.scale
        ]
        ++ lib.optionals (output.position != null) [
          "--pos"
          output.position
        ]
        ++ lib.optionals output.primary [ "--primary" ];

      # X applies the output transforms but keeps the previous, larger
      # framebuffer on the first invocation, leaving dead space around the
      # outputs. A second identical invocation shrinks it to the requested --fb
      # size, so only apply the command once when no framebuffer is requested.
      xrandrCall =
        outputs: framebuffer:
        let
          command =
            "${pkgs.xrandr}/bin/xrandr ${lib.escapeShellArgs (lib.concatMap outputArgs outputs)}"
            + lib.optionalString (framebuffer != null) (" --fb " + lib.escapeShellArg framebuffer);
        in
        lib.optionalString (outputs != [ ]) (
          lib.concatStringsSep "\n" ([ command ] ++ lib.optionals (framebuffer != null) [ command ])
        );

      externalNames = map (output: output.name) (
        lib.filter (output: output.external) config.my.display.outputs
      );

      # Apply the full layout only when every external output is connected;
      # otherwise apply the fallback layout so only the internal panel is used.
      xrandrPrimary =
        let
          externalConnected = lib.concatMapStringsSep " && " (
            name:
            "${pkgs.xrandr}/bin/xrandr --query | ${pkgs.gnugrep}/bin/grep -q ${lib.escapeShellArg "^${name} connected"}"
          ) externalNames;
          full = xrandrCall config.my.display.outputs config.my.display.framebuffer;
          fallback = xrandrCall config.my.display.fallbackOutputs config.my.display.fallbackFramebuffer;
        in
        if externalNames == [ ] then
          full
        else
          ''
            if ${externalConnected}; then
              :
              ${full}
            else
              :
              ${fallback}
            fi
          '';

      startPicom = lib.optionalString config.my.display.picom.enable ''
        ${pkgs.picom}/bin/picom -b --config "$HOME/.config/picom/picom.conf" &
      '';
    in
    {
      options.my.display = {
        picom.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether to start the picom compositor in the X session.";
        };

        picom.backend = lib.mkOption {
          type = lib.types.enum [
            "xrender"
            "glx"
            "egl"
          ];
          default = "xrender";
          description = "Rendering backend used by picom.";
        };

        framebuffer = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Explicit X11 framebuffer size, such as 3648x1080.";
        };

        outputs = lib.mkOption {
          type = lib.types.listOf outputType;
          default = [ ];
          description = "X RandR outputs configured, in order, when the X session starts.";
        };

        fallbackFramebuffer = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Explicit X11 framebuffer size used with fallbackOutputs.";
        };

        fallbackOutputs = lib.mkOption {
          type = lib.types.listOf outputType;
          default = [ ];
          description = "X RandR outputs configured when an external output is not connected.";
        };
      };

      config = {
        # X11 and DWM
        services.xserver = {
          enable = true;

          windowManager.dwm = {
            enable = true;
            package = dwm;
          };
        };

        # Display manager
        services.displayManager.ly = {
          enable = true;

          settings = {
            # Appearance
            animation = "none";
            hide_borders = true;
            hide_version_string = true;
            hide_key_hints = true;
            text_in_center = true;
            box_title = "LOGIN";

            # Clock
            clock = "%A, %d %B  %H:%M";
            bigclock = "en";
            bigclock_seconds = false;
            bigclock_12hr = false;

            # One Dark interface palette (decimal 0xSSRRGGBB)
            bg = 1318684; # #14171C
            fg = 11252415; # #ABB2BF
            border_fg = 6402031; # #61AFEF
            error_bg = 1318684; # #14171C
            error_fg = 31485045; # Bold #E06C75

            full_color = true;
            blank_box = true;

            # Keyboard and password
            numlock = true;
            clear_password = true;
            asterisk = "*";

            # Reapply the TTY palette when Ly resets the terminal.
            term_reset_cmd = "${lyTtyPalette}";
          };
        };

        # Set the palette before Ly starts.
        systemd.services.display-manager.serviceConfig.ExecStartPre = [
          "${lyTtyPalette}"
        ];

        # Custom X session for Ly
        services.xserver.displayManager.session = [
          {
            manage = "window";
            name = "xsession";
            start = ''
              ${pkgs.xrdb}/bin/xrdb -merge "$HOME/.config/X11/Xresources"
              ${pkgs.xsetroot}/bin/xsetroot -xcf "$HOME/.local/share/icons/Simp1eDark/cursors/left_ptr" 24

              ${pkgs.numlockx}/bin/numlockx &
              ${pkgs.setxkbmap}/bin/setxkbmap -model pc104 -layout us -variant alt-intl -option caps:escape &
              # setxkbmap resets autorepeat to the X defaults (660 ms, 25 Hz),
              # so the repeat rate must be applied after it, not before.
              ${pkgs.xset}/bin/xset r rate 300 50 &

              ${pkgs.dunst}/bin/dunst &
              ${pkgs.networkmanagerapplet}/bin/nm-applet &
              ${pkgs.blueman}/bin/blueman-applet &

              ${pkgs.mpd}/bin/mpd &
              until ${pkgs.mpd-mpris}/bin/mpd-mpris \
                -network unix \
                -host "$HOME/.config/mpd/socket" \
                -no-instance \
                >>"$HOME/.cache/X11/mpd-mpris.log" 2>&1; do
                sleep 1
              done &
              ${pkgs.coreutils}/bin/nohup ${pkgs.runtimeShell} -c '
                until ${pkgs.playerctl}/bin/playerctl --list-all 2>/dev/null |
                  ${pkgs.gnugrep}/bin/grep -qx mpd; do
                  ${pkgs.coreutils}/bin/sleep 0.5
                done

                exec "$HOME/.local/bin/mpdnotifications"
              ' >>"$HOME/.cache/X11/mpdnotifications.log" 2>&1 </dev/null &

              ${pkgs.nextcloud-client}/bin/nextcloud \
                --background \
                --logfile "$HOME/.cache/X11/nextcloud.log" \
                --logflush \
                2>&1 &
              # Ly does not run setupCommands itself. Apply the NVIDIA setup
              # before the output layout so the outputs exist when xrandr runs.
              ${config.services.xserver.displayManager.setupCommands}
              ${xrandrPrimary}

              # Start picom after the layout exists so it picks up the final
              # screen size instead of the pre-xrandr framebuffer.
              ${startPicom}
              ${pkgs.xwallpaper}/bin/xwallpaper --zoom "${config.my.wallpaper}" &

              ${dwm}/bin/dwm-bar &
              while ${dwm}/bin/dwm 2>> "$HOME/.cache/X11/xsession-errors"; do
                continue
              done
            '';
          }
        ];
        services.displayManager.defaultSession = "none+xsession";
      };
    };

  flake.modules.homeManager.display =
    {
      config,
      lib,
      osConfig,
      pkgs,
      ...
    }:
    let
      picomConfig =
        lib.replaceStrings
          [ ''backend = "xrender";'' ]
          [ ''backend = "${osConfig.my.display.picom.backend}";'' ]
          (builtins.readFile ../configs/picom/picom.conf);
    in
    {
      home.packages = with pkgs; [
        xwallpaper
        xrandr
        xinit
        xrdb
        picom
      ];

      home.activation.createStateDirs = config.lib.dag.entryAfter [ "writeBoundary" ] ''
        mkdir -p "$HOME/.local/state/xauth" "$HOME/.local/state" "$HOME/.cache/X11"
      '';

      home.file.".config/X11/Xresources".source = ../configs/Xresources;
      home.file.".config/X11/xcompose".source = ../configs/X11/xcompose;
      home.file.".config/picom/picom.conf".text = picomConfig;
    };
}
