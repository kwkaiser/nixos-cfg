{ lib, ... }:
let
  inherit (import ../dendritic-lib.nix { inherit lib; }) mkHmFeature;
in
mkHmFeature "kache" (
  { pkgs, ... }: {
    home.packages = [ pkgs.kache ];

    home.file.".cargo/config.toml".text = ''
      [build]
      rustc-wrapper = "${pkgs.kache}/bin/kache"
    '';

    xdg.configFile."kache/config.toml".text = ''
      [cache]
      local_max_size = "40GiB"
    '';
  }
)
