{ pkgs, lib, ... }:
{
  # Epiphany-WebExtensions: aktivieren und beide Extensions einschalten.
  # Schema org.gnome.Epiphany.web lebt unter /org/gnome/epiphany/web/;
  # webextensions-active matchet den manifest-Namen (nicht die Extension-ID).
  dconf.settings."org/gnome/epiphany/web" = {
    enable-webextensions = true;
    # Eingebauter Adblocker aus, sonst filtert Epiphany zusätzlich zu uBO.
    enable-adblock = false;
    webextensions-active = [
      "uBlock Origin"
      "KDBX Keychain"
    ];
  };

  # Epiphany lädt WebExtensions aus ~/.local/share/epiphany/web_extensions/
  # als entpackte Verzeichnisse mit manifest.json (kein Symlink: der Scan
  # nutzt G_FILE_QUERY_INFO_NOFOLLOW_SYMLINKS). Die beiden Extensions werden
  # aus ihren Quell-Repos gebaut (pkgs.local.*, Commit-gepinnt) und hier pro
  # Switch frisch hineinkopiert.
  home.activation.epiphanyWebExtensions = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    EXT_DIR="$HOME/.local/share/epiphany/web_extensions"
    mkdir -p "$EXT_DIR"
    for pair in \
      "uBlock0_1.73.0.firefox.signed.xpi:${pkgs.local.ublock-origin-xpi}" \
      "kdbx-keychain-0.1.10-firefox.xpi:${pkgs.local.kdbx-keychain-xpi}"; do
      name="''${pair%%:*}"
      ext="''${pair#*:}"
      dest="$EXT_DIR/$name"
      # Store-Kopien sind schreibgeschuetzt — ohne chmod scheitert rm -rf.
      chmod -R u+w "$dest" 2>/dev/null || true
      rm -rf "$dest"
      cp -r "$ext" "$dest"
    done
  '';
}
