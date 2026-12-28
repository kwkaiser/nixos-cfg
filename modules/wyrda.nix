{ mkModuleOption, ... }:
let
  hmModule = { inputs, ... }: {
    imports = [ inputs.wyrda.homeModules.default ];

    programs.wyrda = {
      enable = true;
      dictation = {
        enable = true;
        model = "parakeet_unified_en";
        language = "en";
      };
    };
  };
in
{
  options.nixos.modules.wyrda = mkModuleOption { };
  options.darwin.modules.wyrda = mkModuleOption { };
  options.homeManager.modules.wyrda = mkModuleOption { };

  config.homeManager.modules.wyrda = hmModule;

  config.nixos.modules.wyrda = { config, ... }: {
    home-manager.users.${config.mine.username}.imports = [ hmModule ];
  };

  config.darwin.modules.wyrda = { config, ... }: {
    home-manager.users.${config.mine.username}.imports = [ hmModule ];
    homebrew.casks = [ "anomaly-hex" ];
  };
}
