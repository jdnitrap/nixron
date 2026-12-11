{
  buildGoModule,
  lib,
}:
let
  backend = ../../backend;
in
buildGoModule {
  pname = "nixron-agent";
  version = "0.3.0";
  src = backend;
  subPackages = [ "cmd/nixron-agent" ];
  vendorHash = null;

  meta = with lib; {
    description = "Nixron deployment and health agent";
    license = licenses.asl20;
  };
}
