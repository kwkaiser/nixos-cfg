{lib, ...}: let
  inherit (import ../../dendritic-lib.nix {inherit lib;}) mkHmFeature;
in
  mkHmFeature "claude" (
    {
      pkgs,
      lib,
      config,
      inputs,
      ...
    }: let
      workInstructions =
        builtins.readFile ./CLAUDE.md
        + lib.optionalString (config.mine.claude.extraInstructions != "") "\n${config.mine.claude.extraInstructions}";
    in {
      imports = [
        ./_settings.nix
        ./_keybindings.nix
        ./_mcp.nix
        ./_wrappers.nix
        ./_sync.nix
      ];

      options.mine.claude.extraInstructions = lib.mkOption {
        type = lib.types.lines;
        default = "";
        description = "Extra instructions appended to the `ccp` instance's CLAUDE.md and Codex's AGENTS.md.";
      };

      config.home.sessionVariables.CLAUDE_CODE_CERT_STORE = "bundled";

      config.home.packages = with pkgs; [
        claude-code
        inputs.nixpkgs-darwin-cached.legacyPackages.${pkgs.stdenv.hostPlatform.system}.ccusage
        claude-monitor
        nodejs
      ];

      config.home.file.".claude/CLAUDE.md".text = workInstructions;
      config.home.file.".claude-personal/CLAUDE.md".source = ./CLAUDE.md;
      config.home.file.".codex/AGENTS.md".text = workInstructions;
    }
  )
