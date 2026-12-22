# Eigene Pakete aus packages/ — alle unter pkgs.local.<name>.
# Warum ein eigener Teilbaum: diese Namen gibt es in nixpkgs nicht, sie gehoeren
# nicht in den globalen Namensraum, und ein spaeteres Upstream-Paket mit
# gleichem Namen kollidiert so nicht (pkgs.local.x gewinnt nicht gegen pkgs.x).
# Kein Modul und kein Host referenziert packages/ per Pfad — dieses Overlay ist
# die einzige Stelle, die den Ordner kennt. Neue Datei in packages/ => hier
# einen Eintrag ergaenzen und in flake.nix `overlays.local` aktivieren.
{ }:
{
  local = final: prev: {
    local = prev.local or { } // {
      helium = final.callPackage ../packages/helium.nix { };
      libsoup-h2-trailers = final.callPackage ../packages/libsoup-h2-trailers.nix { };
      epiphany-webext = final.callPackage ../packages/epiphany-webext.nix {
        inherit (final.local) libsoup-h2-trailers;
      };
      epiphany-webext-bundle = final.callPackage ../packages/epiphany-webext-bundle.nix {
        inherit (final.local) epiphany-webext ublock-origin-xpi kdbx-keychain-xpi;
      };
      ublock-origin-xpi = final.callPackage ../packages/ublock-origin-xpi.nix { };
      kdbx-keychain-xpi = final.callPackage ../packages/kdbx-keychain-xpi.nix { };
      hanabi = final.callPackage ../packages/hanabi.nix { };
      terminal-browser = final.callPackage ../packages/terminal-browser.nix { };
      moonlight-web = final.callPackage ../packages/moonlight-web.nix { };
      sunshine-display-mode = final.callPackage ../packages/sunshine-display-mode { };
    };
  };
}
