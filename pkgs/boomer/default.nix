{
  fetchFromGitHub,
  lib,
  libGL,
  libx11,
  libxext,
  libxrandr,
  nim,
  stdenv,
}:

let
  x11 = fetchFromGitHub {
    owner = "nim-lang";
    repo = "x11";
    rev = "29aca5e519ebf5d833f63a6a2769e62ec7bfb83a";
    hash = "sha256-jBNsv8meDvF2ySKewbA+rF2XS+gqydZUl1xhEevD15o=";
  };

  opengl = fetchFromGitHub {
    owner = "nim-lang";
    repo = "opengl";
    rev = "8e2e098f82dc5eefd874488c37b5830233cd18f4";
    hash = "sha256-v3bMDobYQZqX0anBFIUfZx5q5/vxTHO6PDtKQlf5mgU=";
  };
in
stdenv.mkDerivation {
  pname = "boomer";
  version = "unstable-2026-05-24";

  src = fetchFromGitHub {
    owner = "tsoding";
    repo = "boomer";
    rev = "97189f7ef07859a86420ef11258ca29527774d9c";
    hash = "sha256-GxrPoDU1vj0SGuji/vinRu7WThY/J7LTdIdrOG4WOwo=";
  };

  nativeBuildInputs = [ nim ];

  buildInputs = [
    libGL
    libx11
    libxext
    libxrandr
  ];

  buildPhase = ''
    runHook preBuild

    export NIMCACHE="$TMPDIR/nimcache"
    nim c -d:release \
      --nimcache:"$NIMCACHE" \
      --path:"${x11}" \
      --path:"${opengl}/src" \
      --out:boomer \
      src/boomer.nim

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    install -Dm755 boomer "$out/bin/boomer"

    runHook postInstall
  '';

  meta = {
    description = "Zoomer application for Linux";
    homepage = "https://github.com/tsoding/boomer";
    license = lib.licenses.mit;
    mainProgram = "boomer";
    platforms = lib.platforms.linux;
  };
}
