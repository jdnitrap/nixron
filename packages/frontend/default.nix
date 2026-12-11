{
  stdenv,
  lib,
}:
let
  frontend = ../../frontend;
in
stdenv.mkDerivation {
  pname = "nixron-frontend";
  version = "0.3.0";
  src = frontend;

  phases = [ "installPhase" ];

  installPhase = ''
    mkdir -p $out
    cp -r $src/dist/* $out/ || true
  '';

  meta = with lib; {
    description = "Nixron dashboard frontend (Vue 3)";
    license = licenses.asl20;
  };
}
