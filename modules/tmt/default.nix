{ lib, ... }:
let
  inherit (import ../../dendritic-lib.nix { inherit lib; }) mkHmFeature;
in
mkHmFeature "tmt" (
  { inputs, pkgs, ... }:
  {
    home.packages = [
      (inputs.tmt-go.packages.${pkgs.stdenv.hostPlatform.system}.tmt.override {
        wrapperEnv.TMT_CLONE = "node_modules target .env .env.local .env.mcp";
      })
    ];
  }
)
