{ lib, ... }:
let
  inherit (import ../dendritic-lib.nix { inherit lib; }) mkHmFeature;
in
mkHmFeature "wyrda" (
  { inputs, ... }:
  {
    imports = [ inputs.wyrda.homeModules.default ];

    programs.wyrda.enable = true;
  }
)
