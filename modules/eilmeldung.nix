{ lib, ... }:
let
  inherit (import ../dendritic-lib.nix { inherit lib; }) mkHmFeature;
in
mkHmFeature "eilmeldung" {
  programs.eilmeldung.enable = true;
}
