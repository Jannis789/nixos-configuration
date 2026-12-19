# GUI-Adapter: Epiphany-WebExtensions aktivieren und Policies ausrollen.
# Die Optionen liegen in modules/options/epiphany.nix.
{ config, lib, ... }:
let
  cfg = config.epiphany.policies;
in
{
  # Schema org.gnome.Epiphany.web lebt unter /org/gnome/epiphany/web/.
  dconf.settings."org/gnome/epiphany/web" = {
    enable-webextensions = true;
    # Eingebauter Adblocker aus, sonst filtert Epiphany zusätzlich zu uBO.
    enable-adblock = false;
  };

  # Der Fork liest <config>/epiphany/policies.json (Firefox-Enterprise-Format)
  # beim Start und lädt force_installed-Extensions direkt aus install_url —
  # kein Kopieren nach ~/.local/share/epiphany/web_extensions und kein
  # Eintrag in webextensions-active nötig.
  xdg.configFile."epiphany/policies.json" = lib.mkIf (cfg.extensionSettings != { }) {
    text = builtins.toJSON {
      ExtensionSettings = cfg.extensionSettings;
    };
  };
}
