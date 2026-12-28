{mkDarwinSystem, ...} @ topArgs: {
  flake.darwinConfigurations."personal-macbook" = mkDarwinSystem (
    {
      lib,
      config,
      ...
    }: {
      imports = with topArgs.config.darwin.modules; [
        identity
        base
        git
        nix-settings
        stylix
        anki
        aero
        macos-minimal
        macos-no-autostart
        macos-snappy
        macos-perf
        node
        neovim
        kitty
        firefox
        zsh
        keepass
        secretspec
        tofu
        syncthing
        cursor
        steam
        notes
        messaging
        ssh
        docker
        work
        agent
        misc-cli-util
        tmux
        tmt
        homelab-hosts-file
        tailscale
        flyio
        firebase
        openbooks
        wireguard
        sikarugir
        spotlight
        herdr
        python
        cubby
        kache
      ];

      nixpkgs.hostPlatform = lib.mkDefault "aarch64-darwin";
      system.stateVersion = 5;

      networking.hostName = "personal-macbook";

      mine.username = "kwkaiser";
      mine.flakeHost = "personal-macbook";
      mine.git.signCommits = true;
      mine.syncthing.deviceName = "personal-macbook";
      mine.ssh.server.enable = false;

      documentation.doc.enable = false;
      system.tools.darwin-uninstaller.enable = false;

      homebrew.enable = true;
      homebrew.onActivation.cleanup = "zap";

      system.defaults.dock.persistent-apps = ["${config.mine.homeDir}/Applications/Home Manager Apps/Firefox.app"];

      home-manager.users.${config.mine.username} = {
        mine.agent = {
          claude.enable = true;
          opencode.enable = true;
          defaultHarness = "opencode";
        };
      };
    }
  );
}
