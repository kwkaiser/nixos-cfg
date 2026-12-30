{mkDarwinSystem, ...} @ topArgs: {
  flake.darwinConfigurations."work-macbook" = mkDarwinSystem (
    {
      lib,
      pkgs,
      config,
      ...
    }: {
      imports = with topArgs.config.darwin.modules; [
        identity
        base
        git
        herdr
        nix-settings
        stylix
        python

        aero
        macos-no-autostart
        neovim
        kitty
        firefox
        zsh
        keepass
        node
        work
        secretspec
        ssh
        docker
        agent
        misc-cli-util
        tmux
        tmt
        gh-dash
        rust
        kache
        tailscale
        graphviz
        java
        sftp-browser
        cubby
      ];

      nixpkgs.hostPlatform = lib.mkDefault "aarch64-darwin";
      system.stateVersion = 5;

      mine.username = "kkaiser";
      mine.email = "kkaiser@lila.ai";
      mine.flakeHost = "work-macbook";
      mine.git.signCommits = true;
      mine.builder.enable = false;
      mine.git.signingKey = config.mine.git.signingKeys.work;
      # mine.syncthing.deviceName = "work-macbook";
      mine.ssh.server.enable = false;
      mine.docker.backend = "colima";

      mine.aero.displayLayout = let
        leftPortraitDell = "57D33AAE-DAF8-4556-9ED5-86FDCE8F28B7";
        middleLandscapeDell = "FF43FD1C-0F60-4A49-9189-78928056144B";
        builtIn = "37D8832A-2D66-02CA-B9F7-8F30A301B230";
      in [
        "id:${leftPortraitDell} res:1200x1920 hz:60 color_depth:8 enabled:true scaling:off origin:(-3120,-1200) degree:270"
        "id:${middleLandscapeDell} res:1920x1200 hz:60 color_depth:8 enabled:true scaling:off origin:(-1920,-1200) degree:0"
        "id:${builtIn} res:1512x982 hz:120 color_depth:8 enabled:true scaling:on origin:(0,0) degree:0"
      ];

      documentation.doc.enable = false;
      system.tools.darwin-uninstaller.enable = false;

      system.defaults.dock.persistent-apps = map (app: "${config.mine.homeDir}/Applications/Home Manager Apps/${app}.app") ["Firefox" "kitty"];

      homebrew.enable = true;
      homebrew.casks = [
        "pgadmin4"
        "loom"
      ];

      home-manager.users.${config.mine.username} = {
        programs.cubby.defaultModel = "amazon-bedrock/us.anthropic.claude-opus-5-6";

        mine.agent = {
          claude.enable = true;
          defaultProfile = "work";
          profiles.work.mcpServers.grafana = {
            command = "${pkgs.mcp-grafana}/bin/mcp-grafana";
            env = {
              GRAFANA_URL = "\${GRAFANA_URL}";
              GRAFANA_SERVICE_ACCOUNT_TOKEN = "\${GRAFANA_SERVICE_ACCOUNT_TOKEN}";
            };
          };
        };
      };
    }
  );
}
