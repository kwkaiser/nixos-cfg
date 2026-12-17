{ pkgs }:
pkgs.flyctl.overrideAttrs (old: {
  checkFlags = [ "-skip=TestSetupGitHubActionsToken|TestVersionWithoutHostname" ];
})
