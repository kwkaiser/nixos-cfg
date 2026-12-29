{
  pkgs,
  lib,
  config,
  ...
}: let
  cfg = config.mine.agent;
  home = config.home.homeDirectory;

  expandDir = dir:
    if lib.hasPrefix "~/" dir
    then "\"$HOME/${lib.removePrefix "~/" (lib.removeSuffix "/" dir)}/\""
    else "\"${lib.removeSuffix "/" dir}/\"";

  longestFirst = lib.sort (a: b: lib.stringLength a > lib.stringLength b);

  dirCases = field: let
    matching = lib.filter (dir: cfg.dirs.${dir}.${field} != null) (lib.attrNames cfg.dirs);
  in
    lib.concatMapStrings (dir: ''
      ${expandDir dir}*) echo ${cfg.dirs.${dir}.${field}}; return ;;
    '') (longestFirst matching);

  claudeState = dir:
    if dir == ".claude"
    then "unset CLAUDE_CONFIG_DIR"
    else "export CLAUDE_CONFIG_DIR=${lib.escapeShellArg "${home}/${dir}"}";

  profileCases = lib.concatStrings (lib.mapAttrsToList (name: p: ''
      ${name})
        profile_harness=${lib.escapeShellArg (toString p.harness)}
        ${lib.concatStrings (lib.mapAttrsToList (k: v: ''
          export ${k}=${lib.escapeShellArg v}
        '')
        p.env)}
        claude_state() { ${claudeState p.claude.configDir}; }
        ;;
    '')
    cfg.resolved);

  profileEnvKeys = lib.unique (lib.concatMap (p: lib.attrNames p.env) (lib.attrValues cfg.resolved));

  launchers = {
    claude = ''
      claude_state
      if [ -f .tmt ]; then
        trust_dir="$PWD"
        (
          umask 077
          f="''${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json"
          t="$f.$$.tmp"
          if ${pkgs.jq}/bin/jq -e --arg d "$trust_dir" '.projects[$d].hasTrustDialogAccepted == true' "$f" > /dev/null 2>&1; then
            exit 0
          fi
          if [ -f "$f" ]; then
            ${pkgs.jq}/bin/jq --arg d "$trust_dir" '.projects[$d].hasTrustDialogAccepted = true' "$f" > "$t" 2>/dev/null || exit 1
            [ -s "$t" ] || exit 1
          else
            mkdir -p "$(dirname "$f")" || exit 1
            ${pkgs.jq}/bin/jq -n --arg d "$trust_dir" '{projects: {($d): {hasTrustDialogAccepted: true}}}' > "$t" || exit 1
          fi
          mv "$t" "$f" || {
            rm -f "$t"
            exit 1
          }
        ) || echo "agent: could not mark $trust_dir trusted" >&2
      fi
      export CLAUDE_CODE_CERT_STORE="''${CLAUDE_CODE_CERT_STORE:-bundled}"
      flags=(--dangerously-skip-permissions)
      [ -z "$model" ] || flags+=(--model "$model")
      [ -z "$effort" ] || flags+=(--effort "$effort")
      exec ${pkgs.claude-code}/bin/claude "''${flags[@]}" "$@"
    '';
  };

  harnessCases = lib.concatMapStrings (h: ''
    ${h})
    ${launchers.${h}}
      ;;
  '') cfg.enabledHarnesses;

  agent = pkgs.writeShellApplication {
    name = "agent";
    excludeShellChecks = ["SC1090" "SC2034" "SC2329"];
    text = ''
      usage() {
        echo "usage: agent [--profile <${lib.concatStringsSep "|" (lib.attrNames cfg.profiles)}>] [--harness <${lib.concatStringsSep "|" cfg.enabledHarnesses}>] [--model <model>] [--effort <effort>] [args...]" >&2
        exit 1
      }

      dir_profile() {
        case "$PWD/" in
      ${dirCases "profile"}  esac
      }

      dir_harness() {
        case "$PWD/" in
      ${dirCases "harness"}  esac
      }

      profile=""
      harness=""
      model=""
      effort=""
      while [ $# -gt 0 ]; do
        case "$1" in
          -m | --model)
            [ $# -ge 2 ] || usage
            model="$2"
            shift 2
            ;;
          -e | --effort)
            [ $# -ge 2 ] || usage
            effort="$2"
            shift 2
            ;;
          -p | --profile)
            [ $# -ge 2 ] || usage
            profile="$2"
            shift 2
            ;;
          -H | --harness)
            [ $# -ge 2 ] || usage
            harness="$2"
            shift 2
            ;;
          -h | --help) usage ;;
          --)
            shift
            break
            ;;
          *) break ;;
        esac
      done

      [ -n "$profile" ] || profile="$(dir_profile)"
      [ -n "$profile" ] || profile=${lib.escapeShellArg cfg.defaultProfile}

      ${lib.optionalString (profileEnvKeys != []) "unset ${lib.concatStringsSep " " profileEnvKeys}"}
      case "$profile" in
      ${profileCases}  *)
          echo "agent: unknown profile '$profile'" >&2
          exit 1
          ;;
      esac

      [ -n "$harness" ] || harness="$(dir_harness)"
      [ -n "$harness" ] || harness="$profile_harness"
      [ -n "$harness" ] || harness=${lib.escapeShellArg (toString cfg.defaultHarness)}

      for f in .env .env.mcp; do
        if [ -f "$f" ]; then
          set -a
          . "./$f"
          set +a
        fi
      done

      case "$harness" in
      ${harnessCases}  *)
          echo "agent: harness '$harness' is not enabled" >&2
          exit 1
          ;;
      esac
    '';
  };

  agentCompletion = pkgs.writeTextDir "share/zsh/site-functions/_agent" ''
    #compdef agent
    _arguments -s \
      '(-p --profile)'{-p,--profile}'[profile to launch under]:profile:(${lib.concatStringsSep " " (lib.attrNames cfg.profiles)})' \
      '(-H --harness)'{-H,--harness}'[harness to launch]:harness:(${lib.concatStringsSep " " cfg.enabledHarnesses})' \
      '(-m --model)'{-m,--model}'[model to start with]:model:' \
      '(-e --effort)'{-e,--effort}'[reasoning effort]:effort:(low medium high xhigh max)' \
      '(- *)'{-h,--help}'[show usage]' \
      '*::args:_files'
  '';

in {
  config = lib.mkIf (cfg.enabledHarnesses != []) {
    home.packages = [agent agentCompletion];
  };
}
