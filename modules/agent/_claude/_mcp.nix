{
  pkgs,
  lib,
  config,
  ...
}: let
  cfg = config.mine.agent;

  stateFile = dir:
    if dir == ".claude"
    then "$HOME/.claude.json"
    else "$HOME/${lib.escapeShellArg dir}/.claude.json";

  merges = lib.concatStrings (lib.mapAttrsToList (name: p: ''
      $DRY_RUN_CMD mergeMcpServers ${stateFile p.claude.configDir} ${pkgs.writeText "claude-${name}-mcp-servers.json" (builtins.toJSON p.mcpServers)}
    '')
    cfg.resolved);
in {
  config = lib.mkIf cfg.claude.enable {
    home.activation.claudeMcpServers = lib.hm.dag.entryAfter ["claudeSettings"] ''
      mergeMcpServers() {
        f="$1"
        servers="$2"
        if [ -f "$f" ]; then
          ${pkgs.jq}/bin/jq \
            --argjson servers "$(cat "$servers")" \
            '.mcpServers = ((.mcpServers // {}) + $servers)' \
            "$f" > "$f.tmp" && mv "$f.tmp" "$f"
        else
          ${pkgs.jq}/bin/jq -n \
            --argjson servers "$(cat "$servers")" \
            '{mcpServers: $servers}' > "$f"
        fi
      }

      ${merges}    '';
  };
}
