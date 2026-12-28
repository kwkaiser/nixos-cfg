{ lib, ... }:
let
  inherit (import ../../dendritic-lib.nix { inherit lib; }) mkHmFeature;
in
mkHmFeature "tmt" (
  { inputs, pkgs, ... }:
  {
    imports = [ inputs.tmt-go.homeModules.default ];

    home.packages = [
      (inputs.tmt2.packages.${pkgs.stdenv.hostPlatform.system}.tmt.override {
        mainProgram = "tmt2";
      })
    ];

    programs.tmt = {
      enable = true;
      environment.TMT_CLONE = "node_modules target .env .env.local .env.mcp";
    };
  }
)
