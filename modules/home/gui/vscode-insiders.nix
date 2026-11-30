# GUI-Adapter: VS Code Insiders auf dem Desktop (programs.vscode) inkl.
# Extension-Set und Settings-Seeding fuer das Profil.
# Die Optionen liegen in modules/options/vscode-insiders.nix.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.vscode-insiders;
  codeDir = "${config.home.homeDirectory}/.config/Code";
  insidersDir = "${config.home.homeDirectory}/.config/Code - Insiders";
  extensions = [
    "ms-python.python"
    "ms-python.debugpy"
    "ms-python.vscode-pylance"
    "ms-python.vscode-python-envs"
    "jnoortheen.nix-ide"
    "bbenoist.nix"
    "catppuccin.catppuccin-vsc"
    "catppuccin.catppuccin-vsc-icons"
    "rust-lang.rust-analyzer"
    "esbenp.prettier-vscode"
    "redhat.vscode-xml"
    "bodil.blueprint-gtk"
    "dracula-theme.theme-dracula"
    "illixion.vscode-vibrancy-continued"
    "vscjava.vscode-java-pack"
    "vscjava.vscode-java-debug"
    "vscjava.vscode-java-dependency"
    "vscjava.vscode-java-test"
    "vscjava.vscode-maven"
    "vscjava.vscode-gradle"
    "vscjava.vscode-spring-initializr"
    "visualstudioexptteam.vscodeintellicode"
    "ms-vscode.cpptools"
    "ms-vscode.cpptools-extension-pack"
    "ms-vscode.cmake-tools"
    "vadimcn.vscode-lldb"
    "ms-dotnettools.vscode-dotnet-runtime"
  ];

  extPkg =
    name:
    if lib.hasAttrByPath (lib.splitString "." name) pkgs.vscode-extensions then
      lib.attrByPath (lib.splitString "." name) null pkgs.vscode-extensions
    else
      throw "vscode extension '${name}' existiert nicht in pkgs.vscode-extensions — bitte aus der Liste entfernen oder Paket ergänzen";
  resolvedExtensions = map extPkg extensions;

  marketplaceExtensions = map pkgs.vscode-utils.extensionFromVscodeMarketplace [
    {
      name = "git-tree-compare";
      publisher = "letmaik";
      version = "1.20.0";
      hash = "sha256-RoTj1ORmYnapsXHx3x4kafa7rWeRKPlKofD/pa8GbCQ=";
    }
    {
      name = "vscode-boot-dev-pack";
      publisher = "vmware";
      version = "0.2.2";
      hash = "sha256-4Sh/4zGPBGU8XwnLEt8lf9o9i3Ggjz9xsXLHcH4LKEw=";
    }
  ];

in
{
  config = lib.mkIf cfg.enable {
    programs.vscode = {
      enable = true;
      package = cfg.package;
      profiles.default.extensions = resolvedExtensions ++ marketplaceExtensions;
      profiles.default.userSettings = cfg.settings;
    };

    home.activation.vscodeInsiders = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      mkdir -p "${config.home.homeDirectory}/.vscode-insiders"
      mkdir -p "${insidersDir}/User"
      ln -sfn "${codeDir}/User/settings.json" "${insidersDir}/User/settings.json"
      rm -rf "${config.home.homeDirectory}/.vscode-insiders/extensions"
      ln -sfn "${config.home.homeDirectory}/.vscode/extensions" \
        "${config.home.homeDirectory}/.vscode-insiders/extensions"
    '';
  };
}
