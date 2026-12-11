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
    npm install --frozen-lockfile
    npm run build
  '';

  installPhase = ''
    mkdir -p $out
    cp -r dist/* $out/
  '';

  meta = with lib; {
    description = "Nixron dashboard frontend (Vue 3 built with Vite)";
    license = licenses.asl20;
  };
}
