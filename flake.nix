{
  description = "kwkaiser's nixos flakes";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # Pins for Darwin packages that have no aarch64-darwin build in
    # cache.nixos.org on current nixos-unstable yet. Each is the snapshot where
    # its packages are cached; only use them for those packages, on Darwin:
    #   nixpkgs-darwin-cached:   flyctl (devshell.nix, modules/flyio.nix),
    #                            handy (modules/handy.nix)
    #   nixpkgs-darwin-cached-2: anki (modules/anki.nix),
    #                            colima (modules/docker.nix),
    #                            opencode (modules/agent/_opencode.nix),
    #                            herdr (modules/herdr.nix)
    nixpkgs-darwin-cached.url = "github:nixos/nixpkgs/f9a75f41be3a74eab55d3a7679d34ad6cc0da977";

    nixpkgs-darwin-cached-2.url = "github:nixos/nixpkgs/23bf3288d87fd6d46b0f2ef6e7050b770839f5d6";

    # Internal repo: fetched over ssh so nix uses the same key as `git clone`,
    # rather than needing a PAT the way the homebrew tap's formula does.
    lila-auth-cli = {
      url = "git+ssh://git@github.com/lilasci-dev/lila-auth-cli?ref=refs/tags/v0.6.0";
      flake = false;
    };

    lila-skills = {
      url = "git+ssh://git@github.com/lilasci-dev/skills";
      flake = false;
    };

    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    hyprland.url = "github:hyprwm/Hyprland/ca90dfb0e736d187603d55c234ae34fa8834accf";

    stylix = {
      url = "github:danth/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nvf = {
      url = "github:NotAShelf/nvf";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    import-tree.url = "github:vic/import-tree";

    anki = {
      url = "git+https://git.kwkaiser.io/kwkaiser/anki";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    tmt-go = {
      url = "git+https://git.kwkaiser.io/kwkaiser/tmt";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    tmt2 = {
      url = "git+https://git.kwkaiser.io/kwkaiser/tmt?ref=tmt2";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    cubby = {
      url = "git+https://git.kwkaiser.io/kwkaiser/cubby";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
}
