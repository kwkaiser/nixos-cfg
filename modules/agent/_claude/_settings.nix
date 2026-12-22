{
  pkgs,
  lib,
  config,
  ...
}: let
  tmtHooks = lib.optionalAttrs (config.programs.tmt.enable or false) (
    let
      tmt = lib.getExe config.programs.tmt.finalPackage;
      hook = command: timeout: [
        {
          hooks = [
            {
              type = "command";
              inherit command timeout;
            }
          ];
        }
      ];
    in {
      WorktreeCreate = hook "${tmt} __worktree" 600;
      SubagentStart = hook "${tmt} __subagent start" 30;
      SubagentStop = hook "${tmt} __subagent stop" 120;
    }
  );

  forbiddenPattern = lib.concatStringsSep "|" config.mine.agent.forbiddenCommands;

  claudeSettings = {
    env = {
      ENABLE_LSP_TOOL = "1";
      CLAUDE_CODE_NO_FLICKER = "1";
      FORCE_HYPERLINK = "1";
    };

    preferredNotifChannel = "terminal_bell";
    editorMode = "vim";
    diffSidebarOpen = false;
    voice = {
      enabled = true;
      mode = "hold";
    };

    enabledPlugins = {
      "context-mode@claude-context-mode" = true;
    };

    hooks = tmtHooks // {
      PreToolUse = [
        {
          matcher = "Bash";
          hooks = [
            {
              type = "command";
              command = ''
                if cat | grep -qE '${forbiddenPattern}'; then
                  echo 'Blocked: This command is not allowed' >&2
                  exit 2
                fi
              '';
            }
          ];
        }
      ];
      Stop = [
        {
          hooks = [
            {
              type = "command";
              command = "stdin=$(cat); echo \"$(date -Iseconds) $stdin\" >> /tmp/claude-stop-debug.log; active=$(tmux display -t \"$TMUX_PANE\" -p '#{window_active}'); attached=$(tmux display -t \"$TMUX_PANE\" -p '#{session_attached}'); if [ \"$active\" = \"0\" ] || [ \"$attached\" = \"0\" ]; then tmux set-window-option -t \"$TMUX_PANE\" @notified 1; fi";
            }
          ];
        }
      ];
      Notification = [
        {
          hooks = [
            {
              type = "command";
              command = "active=$(tmux display -t \"$TMUX_PANE\" -p '#{window_active}'); attached=$(tmux display -t \"$TMUX_PANE\" -p '#{session_attached}'); if [ \"$active\" = \"0\" ] || [ \"$attached\" = \"0\" ]; then tmux set-window-option -t \"$TMUX_PANE\" @notified 1; fi";
            }
          ];
        }
      ];
    };
  };

  claudeDirs = lib.concatMapStringsSep " " (p: "\"$HOME\"/${lib.escapeShellArg p.claude.configDir}") (lib.attrValues config.mine.agent.resolved);

  claudeSettingsFile = pkgs.writeText "claude-settings.json" (builtins.toJSON claudeSettings);

  claude-settings-merge = pkgs.writeShellApplication {
    name = "claude-settings-merge";
    runtimeInputs = [pkgs.jq];
    text = builtins.readFile ./settings-merge.sh;
  };
in {
  config = lib.mkIf config.mine.agent.claude.enable {
    home.activation.claudeSettings = lib.hm.dag.entryAfter ["writeBoundary"] ''
      for d in ${claudeDirs}; do
        $DRY_RUN_CMD mkdir -p "$d"
        $DRY_RUN_CMD ${claude-settings-merge}/bin/claude-settings-merge \
          "$d/settings.json" ${claudeSettingsFile}
      done
    '';
  };
}
