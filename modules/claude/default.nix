{lib, ...}: let
  inherit (import ../../dendritic-lib.nix {inherit lib;}) mkHmFeature;
in
  mkHmFeature "claude" (
    {
      pkgs,
      inputs,
      ...
    }: {
      imports = [
        ./_settings.nix
        ./_keybindings.nix
        ./_mcp.nix
        ./_wrappers.nix
        ./_sync.nix
      ];

      home.sessionVariables.CLAUDE_CODE_CERT_STORE = "bundled";

      home.packages = with pkgs; [
        claude-code
        inputs.nixpkgs-darwin-cached.legacyPackages.${pkgs.stdenv.hostPlatform.system}.ccusage
        claude-monitor
        nodejs
      ];

      home.file.".claude/CLAUDE.md".source = ./CLAUDE.md;
      home.file.".claude-personal/CLAUDE.md".source = ./CLAUDE.md;
      home.file.".codex/AGENTS.md".source = ./CLAUDE.md;
    }
  )
