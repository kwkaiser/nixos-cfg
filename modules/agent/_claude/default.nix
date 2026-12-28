{
  pkgs,
  lib,
  config,
  ...
}: let
  link = config.lib.file.mkOutOfStoreSymlink;

  profileFiles = _: profile: let
    dir = profile.claude.configDir;
  in
    {
      "${dir}/CLAUDE.md".source = link profile.contextFile;
    }
    // lib.mapAttrs' (skill: _:
      lib.nameValuePair "${dir}/skills/${skill}" {source = link "${profile.skillsDir}/${skill}";})
    profile.skills;
in {
  options.mine.agent.claude.enable = lib.mkEnableOption "Claude Code";

  imports = [
    ./_settings.nix
    ./_keybindings.nix
    ./_mcp.nix
  ];

  config = lib.mkIf config.mine.agent.claude.enable {
    home.sessionVariables.CLAUDE_CODE_CERT_STORE = "bundled";

    home.packages = with pkgs; [
      claude-code
      ccusage
      claude-monitor
      nodejs_24
    ];

    home.file = lib.mkMerge (lib.mapAttrsToList profileFiles config.mine.agent.resolved);
  };
}
