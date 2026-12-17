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
  version = "0.1.0-tag-animation";

  # Dwm tag-switch animation support lives in our ricom fork branch.
  src = fetchFromGitHub {
    owner = "gabrielzschmitz";
    repo = "ricom";
    rev = "86e5bd96d9ff58493e892b6f132da522f0177fd4";
    hash = "sha256-R40grdzvsmIxghZFDVKJBnxAzIpp4MVdqZfd8398QV0=";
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
    printf '%s %s\n' "tag-animation" "nix" > build.info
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
