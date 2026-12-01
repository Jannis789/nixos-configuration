{
  description = "NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";

    nixvim.url = "github:Jannis789/nixvim";

    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    betterfox = {
      url = "github:yokoffing/Betterfox";
      flake = false;
    };

    llm-agents.url = "github:numtide/llm-agents.nix";

    # solid-skills: Agent-Skill (SOLID/TDD/Clean Code) für goose —
    # landet als Skill in ~/.agents/skills/solid (modules/solid-skills.nix)
    solid-skills = {
      url = "github:ramziddin/solid-skills";
      flake = false;
    };

    # heron (ACP-TUI, goose-Backend) oeffentlich aus dem eigenen Repo —
    # kein lokaler Pfad, ein Pin in flake.lock. nixpkgs follows, damit
    # heron gegen denselben Nixpkgs-Stand baut wie das System.
    heron = {
      url = "github:Jannis789/heron";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    epic-games-launcher = {
      url = "github:kjetteren/epic-games-launcher-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Hub-Dashboard unter https://jannis.nix-dev.link/ — reine statische
    # Seite, kein Flake (flake = false). nginx-root via
    # hosts/jannis/configuration.nix; Update mit `nix flake update hub`.
    hub = {
      url = "github:Jannis789/web-control-monitor";
      flake = false;
    };
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      ...
    }@inputs:
    let
      lib = nixpkgs.lib;
      # Public-Key-Material aus dem Repo (siehe secrets/ssh-keys.nix) — der
      # ehemalige path:-Input ~/.config/nixos-secrets ist Geschichte.
      secrets = import ./secrets/ssh-keys.nix;

      overlays = import ./overlays { };

      mkHost =
        {
          system,
          configuration,
          username,
          home,
          hostOverlays ? [ ],
          extraModules ? [ ],
          extraHmSharedModules ? [ ],
        }:
        nixpkgs.lib.nixosSystem {
          inherit system;

          specialArgs = {
            inherit inputs secrets;
          };

          modules = [
            configuration
            home-manager.nixosModules.home-manager
          ]
          ++ extraModules
          ++ [
            {
              nixpkgs.config.allowUnfree = true;
              nixpkgs.overlays = [
                overlays."vscode-insiders"
                overlays.ocr-deu
                overlays.gnome-51
                overlays.local
              ]
              ++ hostOverlays;

              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;

                # Nicht-HM-Dateien an Link-Orten (z. B. die echten
                # Verzeichnisse, die terminal-browsers ensureSetup() über die
                # Skill-Links schreibt) werden beim Switch nach
                # "<name>.hm-backup" verschoben statt den Switch abzubrechen.
                backupFileExtension = "hm-backup";

                extraSpecialArgs = {
                  inherit secrets;
                  betterfox = inputs.betterfox;
                  goosePkg = inputs.llm-agents.packages.${system}.goose-cli;
                  heronPkg = inputs.heron.packages.${system}.default;
                  solidSkills = inputs.solid-skills;
                };

                users.${username} = import home;

                sharedModules = extraHmSharedModules;
              };
            }
          ];
        };
    in
    {
      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt-tree;

      nixosConfigurations.jannis = mkHost {
        system = "x86_64-linux";
        configuration = ./hosts/jannis/configuration.nix;
        username = "jannis";
        home = ./hosts/jannis/home.nix;
        extraHmSharedModules = [ inputs.stylix.homeModules.stylix ];
        hostOverlays = [
          overlays.sunshine-virtual
          overlays.xdg-desktop-portal-gnome-virtual
          overlays.epiphany-webext
          overlays.cockpit-nerdfont
          overlays.grd-vnc
        ];
        extraModules = [ inputs.epic-games-launcher.nixosModules.default ];
      };
    };
}
