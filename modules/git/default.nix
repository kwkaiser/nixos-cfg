{ mkModuleOption, ... }:
let
  signingKeyCommand =
    pkgs: pattern:
    pkgs.writeShellScript "git-signing-key" ''
      key=$(ssh-add -L | while read -r line; do
        fp=$(printf '%s\n' "$line" | ${pkgs.openssh}/bin/ssh-keygen -lf - | cut -d ' ' -f 2)
        case "$fp $line" in
          *${pattern}*)
            printf '%s\n' "$line"
            exit 0
            ;;
        esac
      done)

      [ -n "$key" ] || exit 1
      printf '%s\n' "$key"
    '';

  hmModule =
    {
      config,
      pkgs,
      lib,
      osConfig,
      ...
    }:
    {
      home.packages =
        with pkgs;
        [
          git-trim
          git-delete-merged-branches
          pre-commit
          tea
        ]
        ++ [
          (writeShellScriptBin "git-wt-claim" (builtins.readFile ./wt-claim.sh))
          (writeShellScriptBin "git-wt-release" (builtins.readFile ./wt-release.sh))
          (writeShellScriptBin "git-wt-switch" (builtins.readFile ./wt-switch.sh))
          (writeShellScriptBin "git-wt-delete" (builtins.readFile ./wt-delete.sh))
        ];
      programs.git = {
        enable = true;
        lfs.enable = true;
        signing.format = null;
        includes = lib.optionals osConfig.mine.git.signCommits (
          lib.mapAttrsToList (dir: key: {
            condition = "gitdir:${dir}/";
            contents.gpg.ssh.defaultKeyCommand = "${signingKeyCommand pkgs key}";
          }) osConfig.mine.git.directorySigningKeys
        )
        ++ lib.mapAttrsToList (dir: email: {
          condition = "gitdir:${dir}/";
          contents.user = {
            name = email;
            inherit email;
          };
        }) osConfig.mine.git.directoryEmails;
        settings = {
          user.name = osConfig.mine.email;
          user.email = osConfig.mine.email;
          alias = {
            co = "checkout";
            cf = "!git wt-switch \$(git branch --format='%(refname:short)' | fzf -m | xargs)";
            pl = "pull";
            ps = "push";
            rb = "rebase";
            rbx = "rebase -X ours";
            br = "branch";
            cof = "!git co \$(git branch --format='%(refname:short)' | fzf)";
            df = "!git wt-delete \$(git branch --format='%(refname:short)' | fzf -m | xargs)";
            cleanup = "!git trim --no-update --no-confirm && git worktree prune";
          };
          push.default = "current";
          push.autoSetupRemote = true;
          branch.autoSetupMerge = "always";
          pull.rebase = true;
          init.defaultBranch = "main";
          core.untrackedCache = true;
          core.fsmonitor = pkgs.stdenv.hostPlatform.isDarwin;
        }
        // (
          if osConfig.mine.git.signCommits then
            {
              commit.gpgsign = true;
              gpg.format = "ssh";
              gpg.ssh.defaultKeyCommand = "${signingKeyCommand pkgs osConfig.mine.git.signingKey}";
            }
          else
            { }
        )
        // (
          if pkgs.stdenv.hostPlatform.isDarwin then
            { }
          else
            {
              credential.helper = "${pkgs.gitFull}/libexec/git-core/git-credential-libsecret";
            }
        );
      };
    };

  gitOptions = { config, lib, ... }: {
    options.mine.git.signCommits = lib.mkEnableOption "Whether or not to sign commits with usual key";
    options.mine.git.signingKey = lib.mkOption {
      type = lib.types.str;
      default = config.mine.git.signingKeys.personal;
      description = "SHA256 fingerprint (or public key fragment) of the agent key used to sign commits";
    };
    options.mine.git.signingKeys = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      readOnly = true;
      default = {
        personal = "AAAAB3NzaC1yc2EAAAADAQABAAABgQDTAi1Dr0jHCqvAKGnZzpFy0I7AqB2aDTih8cxq0Q3ZkaAJK0lhbmm";
        work = "RD6eqflf19EJJRF4Hj0NlpBq5Pzz9x7sq4mBe36lya8";
      };
      description = "Known signing keys by name, as SHA256 fingerprints or public key fragments";
    };
    options.mine.git.directorySigningKeys = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {
        "~/Documents/personal" = config.mine.git.signingKeys.personal;
        "~/Documents/lila" = config.mine.git.signingKeys.work;
      };
      description = "Signing keys for repos under a directory, overriding mine.git.signingKey";
    };
    options.mine.git.directoryEmails = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {
        "~/Documents/personal" = "karl@kwkaiser.io";
        "~/Documents/lila" = "kkaiser@lila.ai";
      };
      description = "Commit emails for repos under a directory, overriding mine.email";
    };
  };
in
{
  options.nixos.modules.git = mkModuleOption { };
  options.darwin.modules.git = mkModuleOption { };
  options.homeManager.modules.git = mkModuleOption { };

  config.homeManager.modules.git = hmModule;

  config.nixos.modules.git = { config, ... }: {
    imports = [ gitOptions ];
    home-manager.users.${config.mine.username}.imports = [ hmModule ];
  };
  config.darwin.modules.git = { config, ... }: {
    imports = [ gitOptions ];
    home-manager.users.${config.mine.username}.imports = [ hmModule ];
  };
}
