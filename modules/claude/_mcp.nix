{
  pkgs,
  lib,
  config,
  ...
}: let
  tmux-mcp = pkgs.buildNpmPackage {
    pname = "tmux-mcp";
    version = "0.2.2";
    src = pkgs.fetchFromGitHub {
      owner = "nickgnd";
      repo = "tmux-mcp";
      rev = "ec68b1061cf3b0d1faa9c5ef5e3f703918e07ba8";
      hash = "sha256-rZhVjuWRlVSjLthgSKbfuPpQQKP9YC2Pjun/6JQYUo0=";
    };
    npmDepsHash = "sha256-N1j8yBC1zQiUTnpfVw2ppY2kh4kJvT88kpTlB1kCBKY=";
  };

  claude-mermaid = pkgs.buildNpmPackage {
    pname = "claude-mermaid";
    version = "1.6.6";
    src = pkgs.fetchFromGitHub {
      owner = "veelenga";
      repo = "claude-mermaid";
      rev = "c58713771f5f3b4632b8ce907743a050831a5fed";
      hash = "sha256-ViqDL193NOaat526VGFqu4RxZFqvPVenjrq3WacnxcA=";
    };
    npmDepsHash = "sha256-FFHUkPgzDzegWPmk0v9/9OeLrfnS65APDpFKVSX/qAU=";
    npmBuildScript = "build";
    PUPPETEER_SKIP_DOWNLOAD = "true";
    nativeBuildInputs = [pkgs.makeWrapper];
    postInstall = ''
      wrapProgram $out/bin/claude-mermaid \
        --set PUPPETEER_EXECUTABLE_PATH "${
        if pkgs.stdenv.hostPlatform.isDarwin
        then "${pkgs.google-chrome}/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
        else "${pkgs.chromium}/bin/chromium"
      }"
    '';
  };

  claudeMcpServers = {
    mermaid = {
      command = "${claude-mermaid}/bin/claude-mermaid";
    };
    notion = {
      type = "http";
      url = "https://mcp.notion.com/mcp";
    };
    jira = {
      type = "http";
      url = "https://mcp.atlassian.com/v2/mcp";
    };
  };

  claudeMcpServersFile = pkgs.writeText "claude-mcp-servers.json" (builtins.toJSON claudeMcpServers);

  ccpMcpServersFile = pkgs.writeText "claude-ccp-mcp-servers.json" (
    builtins.toJSON (claudeMcpServers // config.mine.claude.extraMcpServers)
  );
in {
  options.mine.claude.extraMcpServers = lib.mkOption {
    type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
    default = {};
    description = "Extra global MCP servers, added to the `ccp` instance only.";
  };

  config.home.packages =
    [claude-mermaid]
    ++ lib.optional config.programs.tmux.enable tmux-mcp;

  config.home.activation.claudeMcpServers = lib.hm.dag.entryAfter ["claudeSettings"] ''
    mergeMcpServers() {
      f="$1"
      servers="$2"
      if [ -f "$f" ]; then
        ${pkgs.jq}/bin/jq \
          --argjson servers "$(cat "$servers")" \
          '.mcpServers = ((.mcpServers // {}) + $servers)' \
          "$f" > "$f.tmp" && mv "$f.tmp" "$f"
      else
        ${pkgs.jq}/bin/jq -n \
          --argjson servers "$(cat "$servers")" \
          '{mcpServers: $servers}' > "$f"
      fi
    }

    $DRY_RUN_CMD mergeMcpServers $HOME/.claude.json ${ccpMcpServersFile}
    $DRY_RUN_CMD mergeMcpServers $HOME/.claude-personal/.claude.json ${claudeMcpServersFile}
  '';
}
