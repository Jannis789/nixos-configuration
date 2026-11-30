# Paket-Overlays: Helium, Hanabi (GNOME-Extension), Terminal-Browser.
{ }:
let
  helium = final: prev: {
    helium = final.callPackage ../packages/helium.nix { };
  };

  hanabi = final: prev: {
    gnomeExtensions = prev.gnomeExtensions // {
      hanabi = final.callPackage ../packages/hanabi.nix { };
    };
  };

  terminal-browser = final: prev: {
    terminal-browser = final.callPackage ../packages/terminal-browser.nix { };
  };
in
{
  inherit
    helium
    hanabi
    terminal-browser
    ;
}
