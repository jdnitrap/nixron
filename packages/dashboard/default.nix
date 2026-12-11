{
  lib,
  python3,
  writeShellApplication,
}:
let
  python = python3.withPackages (
    ps: with ps; [
      # stdlib-only HTTP server in app.py; keep env ready for future deps
    ]
  );
  src = ./src;
in
writeShellApplication {
  name = "nixron-dashboard";
  runtimeInputs = [ python ];
  text = ''
    exec ${python}/bin/python ${src}/app.py "$@"
  '';
}
