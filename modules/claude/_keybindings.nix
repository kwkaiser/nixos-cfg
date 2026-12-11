{
  pkgs,
  lib,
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

  claudeKeybindingsFile = pkgs.writeText "claude-keybindings.json" (
    builtins.toJSON claudeKeybindings
  );
in {
  home.activation.claudeKeybindings = lib.hm.dag.entryAfter ["claudeSettings"] ''
    $DRY_RUN_CMD rm -f $HOME/.claude/keybindings.json $HOME/.claude-personal/keybindings.json
    $DRY_RUN_CMD install -m 644 ${claudeKeybindingsFile} $HOME/.claude/keybindings.json
    $DRY_RUN_CMD install -m 644 ${claudeKeybindingsFile} $HOME/.claude-personal/keybindings.json
  '';
}
