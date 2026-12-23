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
      $DRY_RUN_CMD mergeMcpServers ${stateFile p.claude.configDir} "$HOME/"${lib.escapeShellArg "${p.claude.configDir}/.nix-mcp-servers.json"} ${pkgs.writeText "claude-${name}-mcp-servers.json" (builtins.toJSON p.mcpServersFor.claude)}
    '')
    cfg.resolved);
in {
  config = lib.mkIf cfg.claude.enable {
    home.activation.claudeMcpServers = lib.hm.dag.entryAfter ["claudeSettings"] ''
      mergeMcpServers() {
        f="$1"
        managed="$2"
        servers="$3"
        previous='[]'
        if [ -f "$managed" ]; then
          previous="$(cat "$managed")"
        fi
        if [ -f "$f" ]; then
          ${pkgs.jq}/bin/jq \
            --argjson servers "$(cat "$servers")" \
            --argjson previous "$previous" \
            '.mcpServers = (((.mcpServers // {}) | delpaths([$previous[] | [.]])) + $servers)' \
            "$f" > "$f.tmp" && mv "$f.tmp" "$f"
        else
          ${pkgs.jq}/bin/jq -n \
            --argjson servers "$(cat "$servers")" \
            '{mcpServers: $servers}' > "$f"
        fi
        mkdir -p "$(dirname "$managed")"
        ${pkgs.jq}/bin/jq 'keys' "$servers" > "$managed"
      }

      ${merges}    '';
  };
}
