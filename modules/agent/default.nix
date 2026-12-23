{lib, ...}: let
  inherit (import ../../dendritic-lib.nix {inherit lib;}) mkHmFeature;
in
  mkHmFeature "agent" (
    {
      lib,
      config,
      ...
    }: let
      cfg = config.mine.agent;
      harnesses = ["claude" "opencode"];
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
            MCP servers in Claude Code's `mcpServers` shape (`command`/`args`/`env`,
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
        ./_mcp.nix
        ./_launcher.nix
        ./_claude
        ./_opencode.nix
      ];

      options.mine.agent = {
        claude.enable = lib.mkEnableOption "Claude Code";
        opencode.enable = lib.mkEnableOption "opencode";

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

        contextDir = lib.mkOption {
          type = lib.types.str;
          default = "${config.xdg.configHome}/agents";
          readOnly = true;
          description = "Directory holding each profile's canonical context doc and skills.";
        };

        resolved = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          readOnly = true;
          default = lib.mapAttrs resolve cfg.profiles;
          description = "Each profile merged over `common`, plus its MCP servers per harness and where its context doc and skills are linked.";
        };
      };

      config = lib.mkIf (enabledHarnesses != []) {
        assertions =
          [
            {
              assertion = cfg.defaultHarness == null || lib.elem cfg.defaultHarness enabledHarnesses;
              message = "mine.agent.defaultHarness (${toString cfg.defaultHarness}) must be an enabled harness.";
            }
            {
              assertion = cfg.profiles ? ${cfg.defaultProfile};
              message = "mine.agent.defaultProfile (${cfg.defaultProfile}) is not a defined profile.";
            }
          ]
          ++ lib.concatLists (lib.mapAttrsToList (dir: d: [
              {
                assertion = d.profile == null || cfg.profiles ? ${d.profile};
                message = "mine.agent.dirs.\"${dir}\" uses profile ${toString d.profile}, which is not defined.";
              }
              {
                assertion = d.harness == null || lib.elem d.harness enabledHarnesses;
                message = "mine.agent.dirs.\"${dir}\" uses ${toString d.harness}, which is not enabled.";
              }
            ])
            cfg.dirs)
          ++ lib.concatLists (lib.mapAttrsToList (name: p:
            lib.mapAttrsToList (server: s: {
              assertion = lib.all (h: lib.elem h harnesses) (s.harnesses or []);
              message = "mine.agent.profiles.${name}.mcpServers.${server}.harnesses must only name ${lib.concatStringsSep ", " harnesses}.";
            })
            p.mcpServers)
          cfg.resolved)
          ++ lib.mapAttrsToList (name: p: {
            assertion = p.harness == null || lib.elem p.harness enabledHarnesses;
            message = "mine.agent.profiles.${name}.harness (${toString p.harness}) is not enabled.";
          })
          cfg.profiles;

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

        xdg.configFile = lib.mkMerge (lib.mapAttrsToList (name: profile:
          {
            "agents/${name}/AGENTS.md".text = profile.instructions;
          }
          // lib.mapAttrs' (skill: source:
            lib.nameValuePair "agents/${name}/skills/${skill}" {inherit source;})
          profile.skills)
        cfg.resolved);
      };
    }
  )
