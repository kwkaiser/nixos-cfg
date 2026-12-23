{
  lib,
  config,
  ...
}: let
  cfg = config.mine.agent;
  contextRel = lib.removePrefix "${config.xdg.configHome}/" cfg.contextDir;

  profileFiles = name: profile:
    {
      "${contextRel}/${name}/AGENTS.md".text = profile.instructions;
    }
    // lib.mapAttrs' (skill: source:
      lib.nameValuePair "${contextRel}/${name}/skills/${skill}" {inherit source;})
    profile.skills;
in {
  options.mine.agent.contextDir = lib.mkOption {
    type = lib.types.str;
    default = "${config.xdg.configHome}/agents";
    readOnly = true;
    description = "Directory holding each profile's canonical context doc and skills.";
  };

  config = lib.mkIf (cfg.enabledHarnesses != []) {
    xdg.configFile = lib.mkMerge (lib.mapAttrsToList profileFiles cfg.resolved);
  };
}
