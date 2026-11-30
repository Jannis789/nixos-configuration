# PORT: statisches Dashboard fuer "/" auf dem Haupt-VHost.
# Policy setzt den Wert (hosts/<host>/configuration.nix, Quelle ist der
# Flake-Input `hub`), Adapter ist modules/nixos/services/nginx.nix —
# das Modul kennt weder Repo-Namen noch URL.
{ lib, ... }:
{
  options.services.hub.dashboardRoot = lib.mkOption {
    type = lib.types.nullOr lib.types.path;
    default = null;
    description = ''
      Verzeichnis mit index.html, das nginx als root des VHosts ausliefert
      (hinter Authelia). null = "/" antwortet 404.
    '';
  };
}
