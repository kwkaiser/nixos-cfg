{
  lib,
  config,
  ...
}: let
  cfg = config.mine.agent;
in {
  config = lib.mkIf (cfg.enabledHarnesses != []) {
    mine.agent.common.instructions = builtins.readFile ./AGENTS.md;

    mine.agent.common.skills.handoff = ./skills/handoff;
    mine.agent.common.skills.wrapup = ./skills/wrapup;

    mine.agent.profiles.personal = {};

    mine.agent.forbiddenCommands = [
      "ssh-agent"
      "ssh-add"
      "keepassxc-cli"
      "kpcli"
    ];
  };
}
