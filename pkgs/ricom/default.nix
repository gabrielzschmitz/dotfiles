{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  libGL,
  libglvnd,
  libx11,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxrandr,
  libxrender,
  libxcb,
  libX11,
  mesa,
  makeWrapper,
}:

rustPlatform.buildRustPackage rec {
  pname = "ricom";
  version = "0.1.0-drag-fix";

  # Dwm tag-switch animations and smooth partial-repaint dragging live in our fork.
  src = fetchFromGitHub {
    owner = "gabrielzschmitz";
    repo = "ricom";
    rev = "14caab6523e64e892d5635777eed430d36b0f1bf";
    hash = "sha256-U2DfdhSjgDoPov6ljj/1METvxkP12oaKyn83RBkUtn4=";
  };

  cargoHash = "sha256-dGsX6/J3lxxJVpf0EPzrp2kXzn1oKFdGrkfWocRlR0I=";

  nativeBuildInputs = [
    pkg-config
    makeWrapper
  ];

  buildInputs = [
    libGL
    libglvnd
    mesa
    libx11
    libX11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    libxrender
  ];

  # Headless --help/--version don't need X at build time; skip tests needing display.
  # Upstream bakes build.info via include_str! (git stamp generated out-of-band).
  # Provide deterministic stamp for nix build (no git).
  postPatch = ''
    printf '%s %s\n' "drag-fix" "nix" > build.info
  '';

  postFixup = ''
    for p in $out/bin/ricom $out/bin/ricomctl; do
      if [ -x "$p" ]; then
        wrapProgram "$p" --prefix LD_LIBRARY_PATH : "${
          lib.makeLibraryPath [
            libglvnd
            libGL
            mesa
          ]
        }:/run/opengl-driver/lib"
      fi
    done
  '';

  doCheck = false;

  meta = {
    description = "X11 compositor written in Rust";
    homepage = "https://github.com/tralireza/ricom";
    license = lib.licenses.mpl20;
    mainProgram = "ricom";
    platforms = lib.platforms.linux;
  };
}
