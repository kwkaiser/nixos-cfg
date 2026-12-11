{pkgs, ...}: {
  home.packages = [
    (pkgs.writeShellScriptBin "ccp" ''
      for f in .env .env.mcp; do
        if [ -f "$f" ]; then
          set -a
          . "./$f"
          set +a
        fi
      done
      export CLAUDE_CODE_CERT_STORE="''${CLAUDE_CODE_CERT_STORE:-bundled}"
      ${pkgs.claude-code}/bin/claude --dangerously-skip-permissions
    '')

    (pkgs.writeShellScriptBin "ccpm" ''
      for f in .env .env.mcp; do
        if [ -f "$f" ]; then
          set -a
          . "./$f"
          set +a
      fi
      done
      export CLAUDE_CONFIG_DIR="$HOME/.claude-personal"
      export CLAUDE_CODE_CERT_STORE="''${CLAUDE_CODE_CERT_STORE:-bundled}"
      exec ${pkgs.claude-code}/bin/claude --dangerously-skip-permissions "$@"
    '')
  ];
}
