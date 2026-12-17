{
  fetchFromGitHub,
  lib,
  python3Packages,
  installShellFiles,
}:

python3Packages.buildPythonApplication rec {
  pname = "8bitdo-ultimate2";
  version = "0.1.0-beta.9";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "MiguelSanzBr";
    repo = "8bitdo-ultimate2-linux";
    tag = "v${version}";
    hash = "sha256-hqTNGODOxMgO/S8HcJquybAQMqRs56rcRCnjO4qXfgs=";
  };

  build-system = [ python3Packages.setuptools ];

  # GUI uses tkinter.
  dependencies = [ python3Packages.tkinter ];

  nativeBuildInputs = [ installShellFiles ];

  postInstall = ''
    install -Dm644 udev/70-8bitdo-u2.rules $out/lib/udev/rules.d/70-8bitdo-u2.rules
    install -Dm644 packaging/ultimate2-keepalive.service $out/lib/systemd/user/ultimate2-keepalive.service
    install -Dm644 packaging/u2gui.desktop $out/share/applications/u2gui.desktop
    install -Dm644 packaging/ultimate2.svg $out/share/icons/hicolor/scalable/apps/ultimate2.svg
  '';

  # No tests in nix build (upstream suite needs X/display-oriented bits).
  doCheck = false;

  meta = {
    description = "Linux configurator for 8BitDo Ultimate 2 Wireless controller";
    homepage = "https://github.com/MiguelSanzBr/8bitdo-ultimate2-linux";
    license = lib.licenses.mit;
    mainProgram = "u2ctl";
    platforms = lib.platforms.linux;
  };
}
