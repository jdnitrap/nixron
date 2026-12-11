{
  stdenv,
  lib,
  nodejs,
}:
let
  frontend = ../../frontend;
in
stdenv.mkDerivation {
  pname = "nixron-frontend";
  version = "0.3.0";
  src = frontend;

  nativeBuildInputs = [ nodejs ];

  buildPhase = ''
    npm install
    npm run build
  '';

  installPhase = ''
    mkdir -p $out
    cp -r dist/* $out/
  '';

  meta = with lib; {
    description = "Nixron dashboard frontend";
    license = licenses.asl20;
  };
}
