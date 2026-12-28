{ mkModuleOption, ... }:
let
  hmModule = { inputs, ... }: {
    imports = [ inputs.cubby.homeModules.default ];

    programs.cubby = {
      enable = true;
      settings.auto_tags = {
        enabled = true;
        model = "openrouter/perplexity/pplx-decider-flash-v1.3:free";
      };
      dictation = {
        enable = true;
        model = "parakeet_unified_en";
        language = "en";
      };
    };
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
