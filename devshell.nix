{ pkgs, inputs }:
let
  flyctl =
    if pkgs.stdenv.hostPlatform.isDarwin
    then inputs.nixpkgs-darwin-cached.legacyPackages.${pkgs.stdenv.hostPlatform.system}.flyctl
    else pkgs.flyctl;
in
pkgs.mkShell {
  # nodejs provides npx, used to run the opnsense MCP server declared in
  # .mcp.json - its OPNSENSE_URL/API_KEY/API_SECRET come from the
  # gitignored .env file (already loaded by .envrc), not from here.
  packages = [
    pkgs.nodejs_22
    flyctl
    pkgs.skopeo
  ];
}
