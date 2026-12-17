{ pkgs, ... }:
{
  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;

  time.timeZone = "Europe/Berlin";
  i18n.defaultLocale = "de_DE.UTF-8";
  console.keyMap = "de";

  systemd.targets.suspend.enable = false;
  systemd.targets.sleep.enable = false;

  environment.systemPackages = with pkgs; [
    git
    curl
    vim
    ethtool
    gjs
    local.epiphany-webext
    local.helium
    fragments
    # kdbx-keychain (Phase 5): Desktop-Client für die KDBX auf Dropbox
    # (lokal synchronisiert via rclone, siehe ~/Cloud/kdbx-keychain)
    gnome-secrets
    rustdesk
    gnomeExtensions.blur-my-shell
    gnomeExtensions.caffeine
    gnomeExtensions.clipboard-indicator
    # gnomeExtensions.customize-clock-on-lock-screen # deprecated
    gnomeExtensions.native-screenshot-ui-ocr-extended
    # local.hanabi — vorerst aus (2026-11-30): Live-Wallpaper-Extension,
    # Build/GNOME-51-Kompatibilitaet ungeprueft. Overlay in
    # overlays/local.nix bleibt, damit ein `nix build .#…` jederzeit testbar ist.
    # local.hanabi
    # gnomeExtensions.user-themes # TODO: currently unsupported
    gnomeExtensions.color-picker
    gnomeExtensions.astra-monitor
    gnomeExtensions.dash-to-dock

    (tesseract5.override {
      enableLanguages = [
        "deu"
        "eng"
      ];
    })
  ];
}
