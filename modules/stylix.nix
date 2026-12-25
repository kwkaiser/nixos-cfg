{ mkModuleOption, ... }:
let
  hmModule = { pkgs, lib, config, ... }: let
    c = config.lib.stylix.colors.withHashtag;
    opencodeDesktopTheme = {
      "$schema" = "https://opencode.ai/desktop-theme.json";
      name = "Stylix";
      id = "stylix";
      light = {
        palette = {
          neutral = c.base06;
          ink = c.base00;
          primary = c.base0F;
          accent = c.base0D;
          success = c.base0B;
          warning = c.base0A;
          error = c.base08;
          info = c.base0F;
          interactive = c.base0F;
          diffAdd = c.base0B;
          diffDelete = c.base08;
        };
        overrides = {
          text-weak = c.base01;
          background-stronger = c.base05;
          surface-raised-stronger-non-alpha = c.base05;
        };
        v2Overrides = {
          v2-background-bg-base = c.base06;
          v2-border-border-base = c.base03;
          v2-border-border-strong = c.base02;
          v2-border-border-focus = c.base0F;
        };
      };
      dark = {
        palette = {
          neutral = c.base00;
          ink = c.base05;
          primary = c.base0D;
          accent = c.base0F;
          success = c.base0B;
          warning = c.base0A;
          error = c.base08;
          info = c.base0C;
          interactive = c.base0D;
          diffAdd = c.base0B;
          diffDelete = c.base08;
        };
        overrides = {
          text-weak = c.base04;
          background-stronger = c.base01;
          surface-raised-stronger-non-alpha = c.base01;
          syntax-comment = c.base04;
          syntax-string = c.base0B;
          syntax-keyword = c.base0E;
          syntax-primitive = c.base0D;
          syntax-type = c.base0A;
          syntax-constant = c.base09;
          syntax-punctuation = c.base05;
          syntax-operator = c.base0C;
          syntax-variable = c.base07;
          syntax-info = c.base0C;
          syntax-diff-add = c.base0B;
          syntax-diff-delete = c.base08;
        };
        v2Overrides = {
          v2-background-bg-base = c.base00;
          v2-border-border-base = c.base02;
          v2-border-border-strong = c.base03;
          v2-border-border-focus = c.base0D;
        };
      };
    };
  in {
    # home-manager keeps its own nixpkgs.config, separate from the outer
    # NixOS/darwin one even with useUserPackages - joypixels' unfree-license
    # check runs against whichever config produced the `pkgs.joypixels`
    # value actually forced here, so it needs the acceptance too.
    nixpkgs.config.joypixels.acceptLicense = true;
    # Safe default for every host: dconf activation talks to a real DBus
    # session, which headless hosts (homelab, homelab-vps) don't have and
    # which fails activation outright. Hosts with an actual desktop session
    # (currently just desktop.nix) override this back to `true` with a
    # plain (higher-priority than mkDefault) assignment.
    dconf.enable = lib.mkDefault false;
    stylix.enable = true;
    stylix.image = ../assets/backgrounds/bay-wharf.jpg;
    # Other themes available under https://github.com/tinted-theming/base16-schemes
    stylix.base16Scheme = "${pkgs.base16-schemes}/share/themes/gruvbox-dark-medium.yaml";
    stylix.targets.firefox.profileNames = [ "kwkaiser" ];
    stylix.targets.firefox.colorTheme.enable = true;
    stylix.targets.nvf.enable = false; # Managed by nvf theme instead
    stylix.targets.river.enable = false;
    stylix.enableReleaseChecks = false;
    stylix.fonts.emoji = {
      package = pkgs.joypixels;
      name = "JoyPixels";
    };
    stylix.fonts.monospace = {
      package = pkgs.nerd-fonts.jetbrains-mono;
      name = "JetBrainsMono Nerd Font Mono";
    };
    xdg.configFile."opencode/themes/stylix-desktop.json".text = builtins.toJSON opencodeDesktopTheme;
  };

  systemModule = { config, ... }: {
    # joypixels (used above as the stylix emoji font) is unfree.
    nixpkgs.config.joypixels.acceptLicense = true;
    home-manager.users.${config.mine.username}.imports = [ hmModule ];
  };
in
{
  options.nixos.modules.stylix = mkModuleOption { };
  options.darwin.modules.stylix = mkModuleOption { };
  options.homeManager.modules.stylix = mkModuleOption { };

  config.homeManager.modules.stylix = hmModule;
  config.nixos.modules.stylix = systemModule;
  config.darwin.modules.stylix = systemModule;
}
