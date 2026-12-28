{
  config,
  mkNixosSystem,
  lib,
  ...
}:
{
  flake.nixosModules.homelab-vps =
    { lib, ... }:
    {
      imports =
        with config.nixos.modules;
        [
          identity
          base
          git
          nix-settings
          stylix
          timezone
          vm-testing

          ssh
          k3s
          nfs
          borgmatic
          builder
          nix-cache
          ci-deploy
          kernel-reboot
          node-exporter
          wireguard
          tailscale
          tailnet-dns
          neovim
          module-hardening
          fail2ban
        ]
        ++ [
          ../_homelab-vps/disks.nix
          ../_homelab-vps/hardware.nix
          ../_homelab-vps/net.nix
          ../_homelab-vps/boot.nix
          ../_homelab-vps/vm.nix
        ];

      nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
      system.stateVersion = "25.05";

      mine.flakeHost = "homelab-vps";
      mine.isBuilder = true;
      mine.tailnetDns.address = "100.70.6.57";
      mine.tailnetDns.localNames = [ "git" ];
      mine.nfs.exports = ''
        /bulk-pool 10.42.0.0/16(rw,sync,no_subtree_check,no_root_squash) 10.43.0.0/16(rw,sync,no_subtree_check,no_root_squash) 127.0.0.1(rw,sync,no_subtree_check,no_root_squash)
        /cache-pool 10.42.0.0/16(rw,sync,no_subtree_check,no_root_squash) 10.43.0.0/16(rw,sync,no_subtree_check,no_root_squash) 127.0.0.1(rw,sync,no_subtree_check,no_root_squash)
      '';

      mine.nfs.openFirewall = false;

      zramSwap.enable = true;

      services.journald.settings.Journal = {
        SystemMaxUse = "512M";
        SystemKeepFree = "2G";
        MaxRetentionSec = "7day";
      };
    };

  flake.nixosConfigurations.homelab-vps = mkNixosSystem config.flake.nixosModules.homelab-vps;
}
