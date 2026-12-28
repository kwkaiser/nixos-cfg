{mkModuleOption, ...}: {
  options.nixos.modules.nix-cache = mkModuleOption {};

  config.nixos.modules.nix-cache = {
    config,
    lib,
    pkgs,
    ...
  }: let
    cacheName = "homelab";
    cacheHost = "cache.kwkaiser.io";
    listenAddress = config.mine.nixCacheServer.listen;
    secretsDir = "/etc/nix/attic";
    keypairFile = "${secretsDir}/cache-keypair";
    tokenFile = "${secretsDir}/push-token";
  in {
    options.mine.nixCacheServer.listen = lib.mkOption {
      type = lib.types.str;
      default = "${config.mine.tailnetDns.address}:8080";
      description = "Socket address atticd listens on for the private Nix cache.";
    };

    config = {
      services.atticd = {
        enable = true;
        environmentFile = "${secretsDir}/env";
        settings = {
          listen = listenAddress;
          allowed-hosts = [cacheHost listenAddress];
          api-endpoint = "https://${cacheHost}/";
          storage = {
            type = "local";
            path = "/bulk-pool/nix-cache/storage";
          };
          compression.type = "zstd";
          garbage-collection = {
            interval = "12 hours";
            default-retention-period = "3 months";
          };
        };
      };

      users.groups.atticd = {};
      users.users.atticd = {
        isSystemUser = true;
        group = "atticd";
      };

      systemd.services.atticd = {
        after = ["tailscaled.service"];
        wants = ["tailscaled.service"];
        serviceConfig.DynamicUser = lib.mkForce false;
      };

      systemd.tmpfiles.rules = [
        "d ${secretsDir} 0750 root root -"
        "d /bulk-pool/nix-cache 0750 atticd atticd -"
        "d /bulk-pool/nix-cache/storage 0750 atticd atticd -"
      ];

      networking.firewall.allowedTCPPorts = [8080];
      networking.hosts.${config.mine.tailnetDns.address} = [cacheHost];

      systemd.services.attic-cache-bootstrap = {
        description = "Create the ${cacheName} Attic cache";
        wantedBy = ["multi-user.target"];
        after = ["atticd.service"];
        requires = ["atticd.service"];
        path = [pkgs.coreutils pkgs.curl];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          DynamicUser = true;
          LoadCredential = [
            "keypair:${keypairFile}"
            "token:${tokenFile}"
          ];
        };
        script = ''
          set -eu
          keypair=$(cat "$CREDENTIALS_DIRECTORY/keypair")
          token=$(cat "$CREDENTIALS_DIRECTORY/token")
          payload=$(printf '{"keypair":{"Keypair":"%s"},"is_public":true,"store_dir":"/nix/store","priority":35,"upstream_cache_key_names":["cache.nixos.org-1"]}' "$keypair")
          for _ in $(seq 1 30); do
            code=$(curl -sS -o /dev/null -w '%{http_code}' -X POST \
              -H "Authorization: Bearer $token" \
              -H "Content-Type: application/json" \
              --data "$payload" \
              "http://${listenAddress}/_api/v1/cache-config/${cacheName}" || true)
            case "$code" in
              2*) exit 0 ;;
              000|"") sleep 1 ;;
              *)
                info_code=$(curl -sS -o /dev/null -w '%{http_code}' "http://${listenAddress}/${cacheName}/nix-cache-info" || true)
                if [ "$info_code" = "200" ]; then
                  exit 0
                fi
                echo "attic cache bootstrap failed with HTTP $code" >&2
                exit 1
                ;;
            esac
          done
          echo "attic cache bootstrap timed out waiting for atticd" >&2
          exit 1
        '';
      };

      systemd.services.attic-watch-store = {
        description = "Push new Nix store paths to the ${cacheName} Attic cache";
        wantedBy = ["multi-user.target"];
        after = ["network-online.target" "atticd.service"];
        wants = ["network-online.target"];
        path = [pkgs.attic-client pkgs.coreutils];
        environment.HOME = "/var/lib/attic-watch-store";
        serviceConfig = {
          DynamicUser = true;
          StateDirectory = "attic-watch-store";
          Restart = "on-failure";
          RestartSec = 10;
          LoadCredential = "token:${tokenFile}";
        };
        script = ''
          set -eu
          token=$(cat "$CREDENTIALS_DIRECTORY/token")
          attic login cache "https://${cacheHost}/" "$token"
          exec attic watch-store -j 4 "cache:${cacheName}"
        '';
      };

      environment.systemPackages = [pkgs.attic-client];
    };
  };
}
