{ mkModuleOption, ... }:
let
  hmModule = { inputs, config, lib, ... }: let
    c = config.lib.stylix.colors.withHashtag;
    agent = config.mine.agent or null;
    stripHarnesses = lib.mapAttrs (_: server: removeAttrs server ["harnesses"]);
    agentMcpServers =
      if agent == null
      then {}
      else stripHarnesses agent.common.mcpServers;
    agentMcpProfiles =
      if agent == null
      then {}
      else lib.mapAttrs (_: profile: {mcpServers = stripHarnesses profile.mcpServers;}) agent.profiles;
    theme = {
      "$schema" = "https://opencode.ai/desktop-theme.json";
      name = "Stylix";
      id = "stylix";
      light = {
        palette = {
          neutral = c.base06;
          ink = c.base00;
          primary = c.base0F;
          accent = c.base0D;
          success = c.base0B;
          warning = c.base0A;
          error = c.base08;
          info = c.base0F;
          interactive = c.base0F;
          diffAdd = c.base0B;
          diffDelete = c.base08;
        };
        overrides = {
          text-weak = c.base01;
          background-stronger = c.base05;
          surface-raised-stronger-non-alpha = c.base05;
        };
        v2Overrides = {
          v2-background-bg-base = c.base06;
          v2-border-border-base = c.base03;
          v2-border-border-strong = c.base02;
          v2-border-border-focus = c.base0F;
        };
      };
      dark = {
        palette = {
          neutral = c.base00;
          ink = c.base05;
          primary = c.base0D;
          accent = c.base0F;
          success = c.base0B;
          warning = c.base0A;
          error = c.base08;
          info = c.base0C;
          interactive = c.base0D;
          diffAdd = c.base0B;
          diffDelete = c.base08;
        };
        overrides = {
          text-weak = c.base04;
          background-stronger = c.base01;
          surface-raised-stronger-non-alpha = c.base01;
          syntax-comment = c.base04;
          syntax-string = c.base0B;
          syntax-keyword = c.base0E;
          syntax-primitive = c.base0D;
          syntax-type = c.base0A;
          syntax-constant = c.base09;
          syntax-punctuation = c.base05;
          syntax-operator = c.base0C;
          syntax-variable = c.base07;
          syntax-info = c.base0C;
          syntax-diff-add = c.base0B;
          syntax-diff-delete = c.base08;
        };
        v2Overrides = {
          v2-background-bg-base = c.base00;
          v2-border-border-base = c.base02;
          v2-border-border-strong = c.base03;
          v2-border-border-focus = c.base0D;
        };
      };
    };
  in {
    imports = [ inputs.cubby.homeModules.default ];

    programs.cubby = {
      enable = true;
      keepBuildCache = true;
      mcpServers = agentMcpServers;
      mcpProfiles = agentMcpProfiles;
      mcpProfile = if agent == null then null else agent.defaultProfile;
      settings.auto_tags = {
        enabled = true;
        model = "openrouter/~perplexity/pplx-decider-latest";
      };
      dictation = {
        enable = true;
        model = "parakeet_unified_en";
        language = "en";
      };
    };

    xdg.configFile."opencode/themes/stylix-desktop.json".text = builtins.toJSON theme;

    xdg.configFile."cubby/opencode.json".text = builtins.toJSON {
      "$schema" = "https://opencode.ai/config.json";
      websearch.provider = "exa";
      providers.openrouter.body.provider.zdr = true;
    };
    home.sessionVariables.OPENCODE_CONFIG = lib.mkDefault "${config.xdg.configHome}/cubby/opencode.json";
  };
in
{
  options.nixos.modules.cubby = mkModuleOption { };
  options.darwin.modules.cubby = mkModuleOption { };
  options.homeManager.modules.cubby = mkModuleOption { };

  config.homeManager.modules.cubby = hmModule;

  config.nixos.modules.cubby = { config, ... }: {
    home-manager.users.${config.mine.username}.imports = [ hmModule ];
  };

  config.darwin.modules.cubby = { config, ... }: {
    home-manager.users.${config.mine.username}.imports = [ hmModule ];
    homebrew.casks = [ "anomaly-hex" ];
  };
}
