{ lib, ... }:
let
  inherit (import ../dendritic-lib.nix { inherit lib; }) mkHmFeature;
in
mkHmFeature "kitty" (
  { ... }: {
    programs = {
      kitty = {
        enable = true;
        extraConfig = ''
          confirm_os_window_close 0
          paste_actions no-op

          # Shift+Enter sends newline in Claude Code (even inside tmux/neovim)
          map shift+enter send_text all \x1b\r
          map ctrl+i send_text all \x1bi

          mouse_map ctrl+left release ungrabbed mouse_handle_click link
        '';
      };

    };
  }
)
