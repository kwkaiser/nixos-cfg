{
  config.nixos.modules.nix-cache =
    { config, lib, pkgs, ... }:
    {
      config = lib.mkIf (config.mine.vmTest.tests.nix-cache or false) {
        mine.nixCacheServer.listen = "127.0.0.1:8080";
        systemd.services.attic-watch-store.wantedBy = lib.mkForce [];
        systemd.tmpfiles.rules = ["d /bulk-pool 0755 root root -"];

        system.activationScripts.nixCacheTestSecrets = ''
          ${pkgs.coreutils}/bin/install -d -m 0750 -o root -g root /etc/nix/attic
          ${pkgs.coreutils}/bin/printf '%s\n' 'ATTIC_SERVER_TOKEN_HS256_SECRET_BASE64=dGVzdC1qd3Qtc2VjcmV0' > /etc/nix/attic/env
          ${pkgs.coreutils}/bin/printf '%s\n' 'homelab:41bRMWGBIiU/Fu8y4pzHzbEWuUwaGBJWeRTuKTw0LoPFYKVSomj6VulX1gpmlc6k34TOLgLdYQWmHzSC10dIlg==' > /etc/nix/attic/cache-keypair
          ${pkgs.coreutils}/bin/printf '%s\n' 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJleHAiOjIxMTQwNTY2NjAsIm5iZiI6MTc5ODQ4MDY2MCwic3ViIjoidGVzdCIsImh0dHBzOi8vand0LmF0dGljLnJzL3YxIjp7ImNhY2hlcyI6eyJob21lbGFiIjp7InIiOjEsInciOjEsImNjIjoxLCJjciI6MX19fX0.eaOMbpw0OKKH2R3xv3VE3pl0RrBLG2E9y9VPNe7b44A' > /etc/nix/attic/push-token
          ${pkgs.coreutils}/bin/chmod 600 /etc/nix/attic/env /etc/nix/attic/cache-keypair /etc/nix/attic/push-token
        '';

        mine.vmTest.scripts.nix-cache = ''
          machine.wait_for_unit("atticd.service")
          machine.wait_for_unit("attic-cache-bootstrap.service")
          machine.succeed("${pkgs.curl}/bin/curl -fsS http://127.0.0.1:8080/homelab/nix-cache-info | grep -q 'Priority: 35'")
        '';
      };
    };
}
