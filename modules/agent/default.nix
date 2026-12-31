{lib, mkModuleOption, ...}: let
  harnesses = import ./_harnesses.nix;
  hmModule = {
      lib,
      config,
      ...
    }: let
      cfg = config.mine.agent;
      enabledHarnesses = lib.filter (h: cfg.${h}.enable) harnesses;
      harnessType = lib.types.enum harnesses;
      serverType = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);

      contentOptions = {
        instructions = lib.mkOption {
          type = lib.types.lines;
          default = "";
          description = "Context doc content.";
        };

        mcpServers = lib.mkOption {
          type = serverType;
          default = {};
          description = ''
            MCP servers in the `mcpServers` shape (`command`/`args`/`env`,
            or `type`/`url`/`headers`, with `''${VAR}` env references), translated
            for other harnesses. An optional `harnesses` list limits a server to those
            harnesses; without it, every harness gets the server.
          '';
        };

        skills = lib.mkOption {
          type = lib.types.attrsOf lib.types.path;
          default = {};
          description = "Skill directories (each holding a SKILL.md), keyed by skill name.";
        };
      };

      profileType = lib.types.submodule ({name, ...}: {
        options =
          contentOptions
          // {
            env = lib.mkOption {
              type = lib.types.attrsOf lib.types.str;
              default = {};
              example = {GH_CONFIG_DIR = "~/.config/gh-acme";};
              description = "Environment exported when launching any harness under this profile.";
            };

            harness = lib.mkOption {
              type = lib.types.nullOr harnessType;
              default = null;
              description = "Harness this profile prefers when neither `--harness` nor `dirs` picks one.";
            };

            claude.configDir = lib.mkOption {
              type = lib.types.str;
              default = ".claude-${name}";
              description = "Claude Code config directory, relative to $HOME.";
            };

            opencode = {
              configDir = lib.mkOption {
                type = lib.types.str;
                default = "${config.xdg.configHome}/opencode-${name}";
                description = "opencode config directory.";
              };

              db = lib.mkOption {
                type = lib.types.str;
                default = "${config.xdg.dataHome}/opencode/${name}.db";
                description = "opencode database, which holds its sessions and credentials.";
              };
            };
          };
      });

      serversFor = servers: harness:
        lib.mapAttrs (_: s: removeAttrs s ["harnesses"])
        (lib.filterAttrs (_: s: lib.elem harness (s.harnesses or harnesses)) servers);

      resolve = name: profile: let
        mcpServers = cfg.common.mcpServers // profile.mcpServers;
      in
        profile
        // {
          instructions =
            cfg.common.instructions
            + lib.optionalString (profile.instructions != "") "\n${profile.instructions}";
          inherit mcpServers;
          mcpServersFor = lib.genAttrs harnesses (serversFor mcpServers);
          skills = cfg.common.skills // profile.skills;
          contextFile = "${cfg.contextDir}/${name}/AGENTS.md";
          skillsDir = "${cfg.contextDir}/${name}/skills";
        };
    in {
      imports = [
        ./_assertions.nix
        ./_claude
        ./_context.nix
        ./_defaults.nix
        ./_launcher.nix
        ./_mcp.nix
        ./_opencode.nix
      ];

      options.mine.agent = {
        enabledHarnesses = lib.mkOption {
          type = lib.types.listOf harnessType;
          readOnly = true;
          default = enabledHarnesses;
          description = "Enabled harnesses, in order of preference.";
        };

        defaultHarness = lib.mkOption {
          type = lib.types.nullOr harnessType;
          default =
            if enabledHarnesses == []
            then null
            else lib.head enabledHarnesses;
          defaultText = lib.literalExpression "the first enabled of claude, opencode";
          description = "Harness `agent` launches when no flag, directory or profile picks one.";
        };

        defaultProfile = lib.mkOption {
          type = lib.types.str;
          default = "personal";
          description = "Profile `agent` launches when neither `--profile` nor `dirs` picks one.";
        };

        dirs = lib.mkOption {
          type = lib.types.attrsOf (lib.types.submodule {
            options = {
              profile = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
              };
              harness = lib.mkOption {
                type = lib.types.nullOr harnessType;
                default = null;
              };
            };
          });
          default = {};
          example = {"~/Documents/acme".profile = "acme";};
          description = "Profile and/or harness preferred under each directory (absolute or ~/-prefixed); for each, the longest matching prefix that sets it wins.";
        };

        common = contentOptions;

        profiles = lib.mkOption {
          type = lib.types.attrsOf profileType;
          default = {};
          description = "Named profiles: each is merged over `common` and gets its own auth state in every harness.";
        };

        forbiddenCommands = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Commands every harness refuses to run, even when permissionless.";
        };

        resolved = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          readOnly = true;
          default = lib.mapAttrs resolve cfg.profiles;
          description = "Each profile merged over `common`, plus its MCP servers per harness and where its context doc and skills are linked.";
        };
      };
    };
in {
  options.nixos.modules.agent = mkModuleOption {};
  options.darwin.modules.agent = mkModuleOption {};
  options.homeManager.modules.agent = mkModuleOption {};

  config.homeManager.modules.agent = hmModule;

  config.nixos.modules.agent = {config, ...}: {
    home-manager.users.${config.mine.username}.imports = [hmModule];
  };

  config.darwin.modules.agent = {config, ...}: {
    home-manager.users.${config.mine.username}.imports = [hmModule];
    homebrew.casks = lib.mkIf config.home-manager.users.${config.mine.username}.mine.agent.opencode.enable [
      "opencode-desktop"
    ];
  };
}
