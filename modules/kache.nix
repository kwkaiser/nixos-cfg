{ mkModuleOption, ... }:
let
  maxSize = "40GiB";
  sharedStore = "/Users/Shared/kache";
  nixStoreLink = "/nix/var/cache/kache";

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
      /bin/chmod -R -N ${sharedStore} || echo "could not reset some kache permissions" >&2
      for who in group:nixbld user:${config.mine.username}; do
        /bin/chmod -R +a "$who allow list,search,add_file,add_subdirectory,delete_child,read,write,execute,append,delete,readattr,writeattr,readextattr,writeextattr,readsecurity,file_inherit,directory_inherit" ${sharedStore} || echo "could not grant $who access to some kache files" >&2
      done

      mkdir -p "$(dirname ${nixStoreLink})"
      if [ ! -L ${nixStoreLink} ]; then
        rmdir ${nixStoreLink} 2>/dev/null || true
      fi
      if [ -L ${nixStoreLink} ] || [ ! -e ${nixStoreLink} ]; then
        ln -sfn ${sharedStore} ${nixStoreLink}
      else
        echo "${nixStoreLink} already has contents; move them to ${sharedStore} to share the cache" >&2
      fi
    '';
  };
}
