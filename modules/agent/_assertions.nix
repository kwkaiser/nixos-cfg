{
  lib,
  config,
  ...
}: let
  cfg = config.mine.agent;
  harnesses = import ./_harnesses.nix;

  check = assertion: message: {inherit assertion message;};

  serverChecks = path: servers:
    lib.mapAttrsToList (server: s:
      check
      (lib.all (h: lib.elem h harnesses) (s.harnesses or []))
      "mine.agent.${path}.mcpServers.${server}.harnesses must only name ${lib.concatStringsSep ", " harnesses}.")
    servers;

  dirChecks = lib.concatLists (lib.mapAttrsToList (dir: d: [
    (check
      (d.profile == null || cfg.profiles ? ${d.profile})
      "mine.agent.dirs.\"${dir}\" uses profile ${toString d.profile}, which is not defined.")
    (check
      (d.harness == null || lib.elem d.harness cfg.enabledHarnesses)
      "mine.agent.dirs.\"${dir}\" uses ${toString d.harness}, which is not enabled.")
  ]) cfg.dirs);

  profileChecks = lib.concatLists (lib.mapAttrsToList (name: p:
    [(check
      (p.harness == null || lib.elem p.harness cfg.enabledHarnesses)
      "mine.agent.profiles.${name}.harness (${toString p.harness}) is not enabled.")]
    ++ serverChecks "profiles.${name}" p.mcpServers) cfg.profiles);
in {
  config = lib.mkIf (cfg.enabledHarnesses != []) {
    assertions =
      [
        (check
          (cfg.defaultHarness == null || lib.elem cfg.defaultHarness cfg.enabledHarnesses)
          "mine.agent.defaultHarness (${toString cfg.defaultHarness}) must be an enabled harness.")
        (check
          (cfg.profiles ? ${cfg.defaultProfile})
          "mine.agent.defaultProfile (${cfg.defaultProfile}) is not a defined profile.")
      ]
      ++ dirChecks
      ++ serverChecks "common" cfg.common.mcpServers
      ++ profileChecks;
  };
}
