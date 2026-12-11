{pkgs, ...}: {
  home.packages = [
    (pkgs.writeShellApplication {
      name = "claude-sync";
      runtimeInputs = [
        pkgs.jq
        pkgs.rsync
        pkgs.openssh
      ];
      excludeShellChecks = ["SC2016"];
      text = builtins.readFile ./claude-sync.sh;
    })
  ];
}
