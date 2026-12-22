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
  version = "0.1.0-capture-exclude";

  # Dwm tag animations, smooth dragging, and config-driven screenshot exclusion live in our fork.
  src = fetchFromGitHub {
    owner = "gabrielzschmitz";
    repo = "ricom";
    rev = "902e0f9809ba9047de287edb2bcbccaadab546d1";
    hash = "sha256-5LgFkV3aTuPNrf0Vf+5OCwiJXY0a4BT02N4xJaFP3Tc=";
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
    printf '%s %s\n' "capture-exclude" "nix" > build.info
  '';

  postInstall = ''
    cargo install --offline --locked --path crates/ricomctl --root "$out"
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
