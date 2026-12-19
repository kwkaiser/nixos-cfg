{ lib, ... }:
let
  inherit (import ../dendritic-lib.nix { inherit lib; }) mkHmFeature;
in
mkHmFeature "openbooks" (
  { pkgs, ... }: {
    home.packages = [ pkgs.openbooks ];
  }
)
