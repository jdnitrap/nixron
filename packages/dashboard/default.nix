{
  buildGoModule,
  lib,
}:
let
  backend = ../../backend;
in
buildGoModule {
  pname = "nixron-dashboard";
  version = "0.3.0";
  src = backend;
  subPackages = [ "cmd/nixron-dashboard" ];
  vendorHash = null;

  meta = with lib; {
    description = "Nixron dashboard and API server";
    license = licenses.asl20;
  };
}
