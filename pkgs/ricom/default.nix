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
  version = "0-unstable-2026-03-17";

  src = fetchFromGitHub {
    owner = "tralireza";
    repo = "ricom";
    rev = "2bbf96c2e6a65ec055fef0bd9660718009acf5e9";
    hash = "sha256-DnCGx07tmfwPt0AlDDy4NLrUu2vstnUzFf/w5reVFzo=";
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
    printf '%s %s\n' "${src.rev}" "nix" > build.info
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
