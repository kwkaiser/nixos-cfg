{
  pkgs,
  lib,
  config,
  ...
}: let
  claudeKeybindings = {
    "$schema" = "https://www.schemastore.org/claude-code-keybindings.json";
    "$docs" = "https://code.claude.com/docs/en/keybindings";
    bindings = [
      {
        context = "Chat";
        bindings = {
          "ctrl+space" = "voice:pushToTalk";
        };
      }
    ];
  };

  claudeDirs = lib.concatMapStringsSep " " (p: "\"$HOME\"/${lib.escapeShellArg p.claude.configDir}") (lib.attrValues config.mine.agent.resolved);

  claudeKeybindingsFile = pkgs.writeText "claude-keybindings.json" (
    builtins.toJSON claudeKeybindings
  );
in {
  config = lib.mkIf config.mine.agent.claude.enable {
    home.activation.claudeKeybindings = lib.hm.dag.entryAfter ["claudeSettings"] ''
      for d in ${claudeDirs}; do
        $DRY_RUN_CMD rm -f "$d/keybindings.json"
        $DRY_RUN_CMD install -m 644 ${claudeKeybindingsFile} "$d/keybindings.json"
      done
    '';
  };
}
