# PORT (Hexagonal): Optionen fuer VS Code Insiders.
# Implementierungen: modules/home/gui/vscode-insiders.nix (Desktop)
# und modules/nixos/web/vscode-serve-web.nix (Browser) — beide lesen nur
# diese Optionen und kennen sich nicht gegenseitig.
{ lib, pkgs, ... }:
let
  settings = {
    "workbench.sideBar.location" = "right";
    "workbench.colorTheme" = "Catppuccin Mocha";
    "workbench.iconTheme" = "catppuccin-mocha";
    "terminal.integrated.gpuAcceleration" = "off";
    "terminal.integrated.fontFamily" = "FiraCode Nerd Font";
    "terminal.integrated.defaultProfile.osx" = "zsh";
    "terminal.integrated.shellIntegration.enabled" = true;
    "workbench.editor.explorerKind" = "external";
    "editor.macOptionIsMeta" = true;
    "window.systemColorTheme" = "dark";
    "window.autoDetectColorScheme" = false;
    "window.titleBarStyle" = "custom";
    "editor.fontSize" = 12;
    "editor.fontFamily" = "FiraCode Nerd Font";
    "[nix].editor.defaultFormatter" = "jnoortheen.nix-ide";
  };
in
{
  options.programs.vscode-insiders = {
    enable = lib.mkEnableOption "VS Code (Insiders-Wrapper)";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.vscode-insiders;
      description = "VS Code binary. Per-Host wählbar (z.B. Insiders-Overlay).";
    };
    serveWeb = {
      enable = lib.mkEnableOption "Web-UI via serve-web (VS Code im Browser, hinter nginx+Authelia)";
      port = lib.mkOption {
        type = lib.types.port;
        default = 8506;
        description = "Loopback-Port des serve-web-Dienstes (muss zur nginx-location passen).";
      };
      serverBasePath = lib.mkOption {
        type = lib.types.str;
        default = "/vscode";
        description = "Pfad, unter dem serve-web die Web-UI ausliefert (muss exakt der nginx-location entsprechen, ohne trailing slash).";
      };
      defaultFolder = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Ordner, der ohne URL-Parameter im Browser geöffnet wird.";
      };
    };

    # Eine Quelle fuer beide Adapter: GUI und Web zeigen dieselben Settings.
    # (Der Browser-Client von serve-web ignoriert data/User/settings.json —
    # deshalb schreibt der Web-Adapter sie als Machine-Settings aus.)
    settings = lib.mkOption {
      type = lib.types.attrs;
      default = settings;
      description = "Settings, die GUI- und Web-Adapter beide ausrollen.";
    };
  };
}
