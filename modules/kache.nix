{ mkModuleOption, ... }:
let
  maxSize = "40GiB";
  sharedStore = "/nix/var/cache/kache";

  wrapperModule = { pkgs, ... }: {
    home.packages = [ pkgs.kache ];

    home.file.".cargo/config.toml".text = ''
      [build]
      rustc-wrapper = "${pkgs.kache}/bin/kache"
    '';
  };

  hmModule = {
    imports = [ wrapperModule ];

    xdg.configFile."kache/config.toml".text = ''
      [cache]
      local_max_size = "${maxSize}"
    '';
  };
in
{
  options.nixos.modules.kache = mkModuleOption { };
  options.darwin.modules.kache = mkModuleOption { };
  options.homeManager.modules.kache = mkModuleOption { };

  config.homeManager.modules.kache = hmModule;

  config.nixos.modules.kache = { config, ... }: {
    home-manager.users.${config.mine.username}.imports = [ hmModule ];
  };

  config.darwin.modules.kache = { config, ... }: {
    home-manager.users.${config.mine.username}.imports = [ wrapperModule ];

    environment.etc."kache/config.toml".text = ''
      [cache]
      local_store = "${sharedStore}"
      local_max_size = "${maxSize}"
    '';

    system.activationScripts.extraActivation.text = ''
      echo "setting up the shared kache store..." >&2
      mkdir -p ${sharedStore}
      chown root:nixbld ${sharedStore}
      /bin/chmod 0770 ${sharedStore}
      /bin/chmod -N ${sharedStore}
      for who in group:nixbld user:${config.mine.username}; do
        /bin/chmod +a "$who allow list,search,add_file,add_subdirectory,delete_child,read,write,execute,append,delete,readattr,writeattr,readextattr,writeextattr,readsecurity,file_inherit,directory_inherit" ${sharedStore}
      done
    '';
  };
}
