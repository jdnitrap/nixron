{
  buildGoModule,
  lib,
  callPackage,
  makeWrapper,
  withFrontend ? true,
}:
let
  backend = ../../backend;
  frontendPkg = if withFrontend then callPackage ../frontend { } else null;
in
buildGoModule {
  pname = "nixron-dashboard";
  version = "0.3.0";
  src = backend;
  subPackages = [ "cmd/nixron-dashboard" ];
  vendorHash = null;

  nativeBuildInputs = [ makeWrapper ];

  postInstall = lib.optionalString withFrontend ''
    echo "Installing frontend from ${frontendPkg}"
    mkdir -p $out/share/nixron-dashboard
    cp -v -r ${frontendPkg}/* $out/share/nixron-dashboard/ 2>&1 || true
    echo "Wrapping binary"
    wrapProgram $out/bin/nixron-dashboard \
      --set NIXRON_FRONTEND_DIR $out/share/nixron-dashboard
    echo "Wrapped"
  '';

  meta = with lib; {
    description = "Nixron dashboard and API server";
    license = licenses.asl20;
  };
}
