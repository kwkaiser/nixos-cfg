{ lib, ... }:
let
  inherit (import ../dendritic-lib.nix { inherit lib; }) mkHmFeature;
in
mkHmFeature "eilmeldung" {
  programs.eilmeldung = {
    enable = true;
    settings = {
      refresh_fps = 60;
      text_max_width = 120;
      zen_mode_show_header = true;
    };
  };
  home.shellAliases.rss = "eilmeldung";
}
