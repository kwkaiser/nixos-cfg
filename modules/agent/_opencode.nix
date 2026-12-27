{
  lib,
  config,
  pkgs,
  inputs,
  ...
}: let
  cfg = config.mine.agent;
  link = config.lib.file.mkOutOfStoreSymlink;
  configHome = config.xdg.configHome;

  toEnvSyntax = value:
    builtins.replaceStrings ["\${"] ["{env:"] value;

  toOpencode = server:
    if server ? url
    then
      {
        type = "remote";
        inherit (server) url;
      }
      // lib.optionalAttrs (server ? headers) {headers = lib.mapAttrs (_: toEnvSyntax) server.headers;}
      // lib.optionalAttrs (server ? oauth.clientId) {oauth.clientId = server.oauth.clientId;}
    else
      {
        type = "local";
        command = [server.command] ++ (server.args or []);
      }
      // lib.optionalAttrs (server ? env) {environment = lib.mapAttrs (_: toEnvSyntax) server.env;};

  skillDescription = source: let
    line = lib.findFirst (lib.hasPrefix "description: ") "description: " (lib.splitString "\n" (builtins.readFile "${source}/SKILL.md"));
  in
    lib.removePrefix "description: " line;

  skillCommand = name: source: {
    description = skillDescription source;
    template = "Load the `${name}` skill and follow it.\n\n$ARGUMENTS";
  };

  profileFiles = _: profile: let
    dir = lib.removePrefix "${configHome}/" profile.opencode.configDir;
  in {
    "${dir}/opencode.json".text = builtins.toJSON (
      {"$schema" = "https://opencode.ai/config.json";}
      // config.programs.opencode.settings
      // {
        mcp = lib.mapAttrs (_: toOpencode) profile.mcpServersFor.opencode;
        permission.bash = lib.genAttrs (map (c: "*${c}*") cfg.forbiddenCommands) (_: "deny");
      }
      // lib.optionalAttrs (profile.skills != {}) {
        skills = [profile.skillsDir];
        commands = lib.mapAttrs skillCommand profile.skills;
      }
    );
    "${dir}/AGENTS.md".source = link profile.contextFile;
    "${dir}/themes".source = link "${configHome}/opencode/themes";
    "${dir}/plugins/tmt-fork.ts".source = ./opencode-plugins/tmt-fork.ts;
  };
in {
  options.mine.agent.opencode.enable = lib.mkEnableOption "opencode";

  config = lib.mkIf cfg.opencode.enable {
    assertions =
      lib.mapAttrsToList (name: p: {
        assertion = lib.hasPrefix "${configHome}/" p.opencode.configDir;
        message = "mine.agent.profiles.${name}.opencode.configDir must be under ${configHome}.";
      })
      cfg.resolved;

    home.packages = lib.mkIf (!pkgs.stdenv.hostPlatform.isDarwin) [pkgs.opencode-desktop];

    programs.opencode = {
      enable = true;
      package = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
        inputs.nixpkgs-darwin-cached-2.legacyPackages.${pkgs.stdenv.hostPlatform.system}.opencode
      );
      mutableSettings = true;
      settings = {
        websearch.provider = "exa";
        providers.openrouter.body.provider.zdr = true;
      };
      tui = lib.mkForce {};
      cli = {
        theme = lib.mkIf (config.programs.opencode.themes ? stylix) {name = "stylix";};
        session = {
          sidebar = "hide";
          tps = false;
        };
        plugins = [
          {
            package = "@leohenon/opencode-vim-plugin@0.2.1";
            options = {
              enabled = true;
              vim_enter_submit = true;
            };
          }
        ];
      };
    };

    xdg.configFile = lib.mkMerge (lib.mapAttrsToList profileFiles cfg.resolved);
  };
}
