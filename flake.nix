{
  description = "kwkaiser's nixos flakes";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # Pinned nixpkgs for claude-code (2.1.88 was yanked from npm)
    #nixpkgs-claude-code.url = "github:nixos/nixpkgs/55f3084e5d0eb14522f5be012562f80681f50886";

    # Pinned nixpkgs for Darwin packages that crash the linker on current
    # nixos-unstable: its ld64/libclang_rt combo crashes (Trace/BPT trap: 5)
    # linking large natively-built binaries (kitty, livekit-libwebrtc/codex).
    nixpkgs-darwin-stable.url = "github:nixos/nixpkgs/nixos-25.11";

    nixpkgs-darwin-cached.url = "github:nixos/nixpkgs/f9a75f41be3a74eab55d3a7679d34ad6cc0da977";

    nixpkgs-darwin-cached-2.url = "github:nixos/nixpkgs/23bf3288d87fd6d46b0f2ef6e7050b770839f5d6";

    # Firefox has no cached aarch64-darwin build in nixpkgs right now (Hydra's
    # darwin firefox job has been failing since 2026-06-22), so use official
    # .dmg builds repackaged as a nix derivation instead of building from source.
    nixpkgs-firefox-darwin.url = "github:bandithedoge/nixpkgs-firefox-darwin";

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
