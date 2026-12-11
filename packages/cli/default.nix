{
  buildGoModule,
  lib,
}:
let
  backend = ../../backend;
in
buildGoModule {
  pname = "nixron";
  version = "0.3.0";
  src = backend;
  subPackages = [ "cmd/nixron" ];
  vendorHash = null;

  meta = with lib; {
    description = "Nixron command-line interface";
    license = licenses.asl20;
  };
}
