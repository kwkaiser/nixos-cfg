{ lib, ... }:
let
  inherit (import ../dendritic-lib.nix { inherit lib; }) mkHmFeature;
in
mkHmFeature "newsflash" (
  { pkgs, ... }: {
    home.packages = [ pkgs.newsflash ];
  }
)
