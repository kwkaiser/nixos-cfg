{ mkModuleOption, ... }:
let
  hmModule =
    {
      lib,
      pkgs,
      osConfig,
      ...
    }:
    let
      kdbxDb = osConfig.mine.tofu.kdbxPath;
      sharedRuntimeInputs = [
        pkgs.coreutils
        pkgs.findutils
        pkgs.gnused
        pkgs.gitMinimal
        pkgs.jq
        pkgs.util-linux
      ]
      ++ lib.optional (!pkgs.stdenv.hostPlatform.isDarwin) pkgs.keepassxc;
      tofuState = pkgs.writeShellApplication {
        name = "tofu-state";
        runtimeInputs = sharedRuntimeInputs;
        text = builtins.replaceStrings [ "@KDBX_DB@" ] [ kdbxDb ] (builtins.readFile ./tofu-state.sh);
      };
      tofu = pkgs.writeShellApplication {
        name = "tofu";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.util-linux
          tofuState
        ];
        text = builtins.replaceStrings [ "@REAL_TOFU@" ] [ "${pkgs.opentofu}/bin/tofu" ] (
          builtins.readFile ./tofu.sh
        );
      };
      tofuStateCompletion = pkgs.writeTextFile {
        name = "tofu-state-completion";
        destination = "/share/zsh/site-functions/_tofu-state";
        text = builtins.readFile ./_tofu-state.zsh;
      };
      tofuCompletion = pkgs.writeTextFile {
        name = "tofu-completion";
        destination = "/share/zsh/site-functions/_tofu";
        text = builtins.readFile ./_tofu.zsh;
      };
    in
    {
      home.packages = [
        tofuState
        tofu
        tofuStateCompletion
        tofuCompletion
      ];
    };

  tofuOptions = { config, lib, ... }: {
    options.mine.tofu.kdbxPath = lib.mkOption {
      type = lib.types.str;
      default = "${config.mine.homeDir}/Documents/keys/keys.kdbx";
      description = "Path to the KeePassXC database storing OpenTofu state.";
    };
  };
in
{
  options.nixos.modules.tofu = mkModuleOption { };
  options.darwin.modules.tofu = mkModuleOption { };
  options.homeManager.modules.tofu = mkModuleOption { };

  config.homeManager.modules.tofu = hmModule;

  config.nixos.modules.tofu = { config, ... }: {
    imports = [ tofuOptions ];
    home-manager.users.${config.mine.username}.imports = [ hmModule ];
  };

  config.darwin.modules.tofu = { config, ... }: {
    imports = [ tofuOptions ];
    home-manager.users.${config.mine.username}.imports = [ hmModule ];
  };
}
