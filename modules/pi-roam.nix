{lib, ...}: let
  inherit (import ../dendritic-lib.nix {inherit lib;}) mkHmFeature;
in
  mkHmFeature "pi-roam" (
    {
      config,
      lib,
      pkgs,
      ...
    }: let
      cfg = config.mine.piRoam;
      agent = config.mine.agent or null;

      profileName =
        if cfg.profile != null
        then cfg.profile
        else if agent != null
        then agent.defaultProfile
        else null;

      profile =
        if agent != null && profileName != null && agent.resolved ? ${profileName}
        then agent.resolved.${profileName}
        else null;

      link = config.lib.file.mkOutOfStoreSymlink;

      piRoam = pkgs.stdenvNoCC.mkDerivation {
        pname = "pi-roam";
        version = "1.12.0";

        src = ./pi-roam;

        npmDeps = pkgs.importNpmLock {npmRoot = ./pi-roam;};
        npmRebuildFlags = ["--ignore-scripts"];

        nativeBuildInputs =
          [
            pkgs.nodejs_26
            pkgs.importNpmLock.npmConfigHook
            pkgs.makeWrapper
          ]
          ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.autoPatchelfHook;

        buildInputs = lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.stdenv.cc.cc.lib;

        dontBuild = true;
        dontStrip = true;

        installPhase = ''
          runHook preInstall

          mkdir -p $out/lib/pi-roam $out/bin
          cp -R node_modules $out/lib/pi-roam/node_modules
          chmod +x $out/lib/pi-roam/node_modules/@earendil-works/pi-env/bin/pi-env-*/*

          makeWrapper ${pkgs.nodejs_26}/bin/node $out/bin/pi-roam \
            --add-flags "$out/lib/pi-roam/node_modules/@earendil-works/pi-roam/dist/pi-roam.js"

          runHook postInstall
        '';

        meta = {
          description = "Pi Roam agent platform";
          homepage = "https://pi.dev/roam";
          license = lib.licenses.mit;
          mainProgram = "pi-roam";
        };
      };

      refusedMcpFields = ["auth" "oauth" "headers" "runOn" "shared"];

      mcpServers =
        lib.filterAttrs (_: server:
          !(server ? harnesses)
          && !(lib.any (field: server ? ${field}) refusedMcpFields))
        (profile.mcpServers or {});
    in {
      options.mine.piRoam.profile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Agent profile mirrored into ~/.config/pi. Defaults to mine.agent.defaultProfile.";
      };

      config = {
        home.packages = [piRoam];

        home.file = lib.mkIf (profile != null) (
          {
            ".config/pi/AGENTS.md".source = link profile.contextFile;
            ".config/pi/mcp.json".text = builtins.toJSON {inherit mcpServers;};
          }
          // lib.mapAttrs' (skill: _:
            lib.nameValuePair ".config/pi/skills/${skill}" {
              source = link "${profile.skillsDir}/${skill}";
            })
          profile.skills
        );

        assertions = lib.optionals (cfg.profile != null) [
          {
            assertion = agent != null && agent.resolved ? ${cfg.profile};
            message = "mine.piRoam.profile (${cfg.profile}) must be defined by the agent module.";
          }
        ];
      };
    }
  )
