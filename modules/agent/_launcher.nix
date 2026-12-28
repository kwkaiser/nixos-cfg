{
  pkgs,
  lib,
  config,
  options,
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
        opencode_config_dir=${lib.escapeShellArg p.opencode.configDir}
        opencode_db=${lib.escapeShellArg p.opencode.db}
        ;;
    '')
    cfg.resolved);

  opencodeCliLayer = config.xdg.configFile."opencode/home-manager-cli.json".source or null;

  profileEnvKeys = lib.unique (lib.concatMap (p: lib.attrNames p.env) (lib.attrValues cfg.resolved));

  mcpJq = ''
    def expand:
      gsub("\\$\\{(?<name>[A-Za-z_][A-Za-z0-9_]*)(?::-(?<default>[^}]*))?\\}";
        if .default == null or env[.name] != null then "{env:\(.name)}" else .default end);
    def server:
      if has("url")
      then {type: "remote", url: (.url | expand)}
           + (if has("headers") then {headers: (.headers | map_values(expand))} else {} end)
           + (if .oauth.clientId then {oauth: {clientId: .oauth.clientId}} else {} end)
      else {type: "local", command: ([.command] + (.args // []) | map(expand))}
           + (if has("env") then {environment: (.env | map_values(expand))} else {} end)
      end;
    $base | .mcp.servers = ((.mcp.servers // {}) + ($mcp[0].mcpServers // {} | map_values(server)))
  '';

  launchers = {
    claude = ''
      claude_state
      if [ -n "''${TMT_DIR:-}" ]; then
        (
          umask 077
          f="''${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json"
          t="$f.$$.tmp"
          if ${pkgs.jq}/bin/jq -e --arg d "$TMT_DIR" '.projects[$d].hasTrustDialogAccepted == true' "$f" > /dev/null 2>&1; then
            exit 0
          fi
          if [ -f "$f" ]; then
            ${pkgs.jq}/bin/jq --arg d "$TMT_DIR" '.projects[$d].hasTrustDialogAccepted = true' "$f" > "$t" 2>/dev/null || exit 1
            [ -s "$t" ] || exit 1
          else
            mkdir -p "$(dirname "$f")" || exit 1
            ${pkgs.jq}/bin/jq -n --arg d "$TMT_DIR" '{projects: {($d): {hasTrustDialogAccepted: true}}}' > "$t" || exit 1
          fi
          mv "$t" "$f" || {
            rm -f "$t"
            exit 1
          }
        ) || echo "agent: could not mark $TMT_DIR trusted" >&2
      fi
      export CLAUDE_CODE_CERT_STORE="''${CLAUDE_CODE_CERT_STORE:-bundled}"
      flags=(--dangerously-skip-permissions)
      [ -z "$model" ] || flags+=(--model "$model")
      [ -z "$effort" ] || flags+=(--effort "$effort")
      exec ${pkgs.claude-code}/bin/claude "''${flags[@]}" "$@"
    '';

    opencode = ''
      export OPENCODE_CONFIG_DIR="$opencode_config_dir"
      export OPENCODE_DB="$opencode_db"
      session_flag=()
      [ -z "$session" ] || session_flag=(--session "$session")
      ${lib.optionalString (opencodeCliLayer != null) ''
        OPENCODE_CLI_CONFIG_CONTENT="$(cat ${opencodeCliLayer})"
        export OPENCODE_CLI_CONFIG_CONTENT
      ''}
      if [ -n "$model" ]; then
        OPENCODE_CONFIG_CONTENT="$(${pkgs.jq}/bin/jq -cn --arg m "$model" --argjson base "''${OPENCODE_CONFIG_CONTENT:-{\}}" '$base + {model: $m}')"
        export OPENCODE_CONFIG_CONTENT
      fi
      if [ -f .mcp.json ]; then
        OPENCODE_CONFIG_CONTENT="$(${pkgs.jq}/bin/jq -cn --argjson base "''${OPENCODE_CONFIG_CONTENT:-{\}}" --slurpfile mcp .mcp.json '${mcpJq}')"
        export OPENCODE_CONFIG_CONTENT
      fi
      [ -z "$effort" ] || echo "agent: opencode does not support --effort, ignoring '$effort'" >&2
      flags=(--standalone --auto "''${session_flag[@]}")
      if [ $# -gt 0 ]; then
        flags+=(--prompt "$1")
        shift
      fi
      exec ${config.programs.opencode.package}/bin/opencode "''${flags[@]}" "$@"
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
        echo "usage: agent [--profile <${lib.concatStringsSep "|" (lib.attrNames cfg.profiles)}>] [--harness <${lib.concatStringsSep "|" cfg.enabledHarnesses}>] [--model <model>] [--effort <effort>] [--session <id>] [args...]" >&2
        exit 1
      }

      dir_profile() {
        case "''${TMT_BASE:-$PWD}/" in
      ${dirCases "profile"}  esac
      }

      dir_harness() {
        case "''${TMT_BASE:-$PWD}/" in
      ${dirCases "harness"}  esac
      }

      profile=""
      harness=""
      model=""
      effort=""
      session=""
      while [ $# -gt 0 ]; do
        case "$1" in
          -s | --session)
            [ $# -ge 2 ] || usage
            session="$2"
            shift 2
            ;;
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
  config = lib.mkIf (cfg.enabledHarnesses != []) (lib.mkMerge [
    {home.packages = [agent agentCompletion];}

    (lib.optionalAttrs (options ? programs.tmt) {
      programs.tmt.settings.agent = "agent";
    })
  ]);
}
