{
  lib,
  stdenv,
  fetchurl,
  perl,
  texinfo,
  acl,
  attr,
  gmp,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "advcpmv";
  version = "1.0";

  src = fetchurl {
    url = "https://ftp.gnu.org/gnu/coreutils/coreutils-9.11.tar.xz";
    hash = "sha256-OUAk7aCllVIXztqc0SAeZdyPo6opwpURNaSVIdV8PMM=";
  };

  patches = [
    (fetchurl {
      name = "advcpmv-1.0-9.11.patch";
      url = "https://raw.githubusercontent.com/jarun/advcpmv/master/advcpmv-1.0-9.11.patch";
      hash = "sha256-j/r7OmJay6gLwXhHg6nHsnslRpKQ+D8i518ujIwyCAQ=";
    })
  ];

  nativeBuildInputs = [
    perl
    texinfo
  ];
  buildInputs = [
    acl
    attr
    gmp
  ];

  configureFlags = [
    "--with-packager=https://nixos.org"
    "--disable-nls"
  ];

  enableParallelBuilding = true;
  doCheck = false;

  installPhase = ''
    runHook preInstall
    install -Dm755 src/cp "$out/bin/cpg"
    install -Dm755 src/mv "$out/bin/mvg"
    runHook postInstall
  '';

  meta = {
    description = "Coreutils cp and mv with a progress bar";
    homepage = "https://github.com/jarun/advcpmv";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    mainProgram = "cpg";
  };
})
