# PORT (Home-Manager): deklarative Epiphany-Extension-Policies.
# Adapter: modules/home/gui/epiphany.nix (schreibt ~/.config/epiphany/policies.json).
# Der epiphany-webext-Fork liest <config>/epiphany/policies.json im
# Firefox-Enterprise-Policies-Format.
{ lib, ... }:
{
  options.epiphany.policies.extensionSettings = lib.mkOption {
    type = lib.types.attrsOf lib.types.attrs;
    default = { };
    example = {
      "uBlock0@raymondhill.net" = {
        installation_mode = "force_installed";
        install_url = "file:///path/to/uBlock0.firefox";
      };
    };
    description = ''
      ExtensionSettings-Einträge (Key = Extension-ID aus
      browser_specific_settings.gecko.id oder Manifest-Name, Value =
      Firefox-Policy-Objekt). Der Fork lädt Einträge mit
      installation_mode = "force_installed" aus install_url (file://-URL
      auf ein entpacktes Extension-Verzeichnis oder .xpi), hält sie immer
      aktiv und erlaubt weder Deaktivieren noch Deinstallieren.
    '';
  };
}
