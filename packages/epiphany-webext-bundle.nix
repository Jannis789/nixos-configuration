{
  epiphany-webext,
  ublock-origin-xpi,
  kdbx-keychain-xpi,
  writeShellApplication,
  coreutils,
  dconf,
}:

# Bundle: Epiphany-WebExtensions-Fork + beide Extensions (uBlock Origin,
# KDBX Keychain) in einem Paket. Der Fork lädt WebExtensions ausschliesslich
# aus ~/.local/share/epiphany/web_extensions/ (echte Verzeichnisse, keine
# Symlinks) und aktiviert sie ueber dconf — beides richtet der Wrapper vor
# dem Start ein. Damit ist das Bundle ein einzelnes, weitergebbares
# "Epiphany mit den 2 Extensions".
let
  extensions = [
    {
      name = "uBlock0_1.73.0.firefox.signed.xpi";
      src = ublock-origin-xpi;
    }
    {
      name = "kdbx-keychain-0.1.10-firefox.xpi";
      src = kdbx-keychain-xpi;
    }
  ];

  seedExtensions = builtins.concatStringsSep "\n" (
    map (ext: ''
      seed_extension ${ext.name} ${ext.src}
    '') extensions
  );
in
writeShellApplication {
  name = "epiphany-webext-bundle";
  runtimeInputs = [
    coreutils
    dconf
  ];
  text = ''
    EXT_DIR="''${XDG_DATA_HOME:-$HOME/.local/share}/epiphany/web_extensions"
    # Ausserhalb von EXT_DIR, sonst versucht der Extension-Scanner des Forks
    # das Stempel-Verzeichnis als Extension zu laden.
    STAMP_DIR="''${XDG_DATA_HOME:-$HOME/.local/share}/epiphany/.webext-bundle-stamps"
    mkdir -p "$EXT_DIR" "$STAMP_DIR"

    # Ersetzt ein vorhandenes Extension-Verzeichnis nur, wenn es aus einem
    # anderen Store-Pfad stammt (Store-Kopien sind schreibgeschuetzt).
    seed_extension() {
      local name="$1" src="$2"
      local dest="$EXT_DIR/$name"
      local stamp="$STAMP_DIR/$name"
      if [[ -f "$stamp" && "$(cat "$stamp")" == "$src" && -f "$dest/manifest.json" ]]; then
        return 0
      fi
      mkdir -p "$STAMP_DIR"
      if [[ -e "$dest" ]]; then
        chmod -R u+w "$dest" 2>/dev/null || true
        rm -rf "$dest"
      fi
      cp -r "$src" "$dest"
      printf '%s' "$src" > "$stamp"
    }

    ${seedExtensions}

    # Beide Extensions aktivieren, eingebauten Adblocker aus (sonst filtert
    # Epiphany zusaetzlich zu uBlock). dconf-Fehler (kein DBus) ignorieren —
    # dann muss der Nutzer die Haken selbst setzen.
    if command -v dconf >/dev/null 2>&1; then
      dconf write /org/gnome/epiphany/web/enable-webextensions true 2>/dev/null || true
      dconf write /org/gnome/epiphany/web/enable-adblock false 2>/dev/null || true
      dconf write /org/gnome/epiphany/web/webextensions-active "['uBlock Origin', 'KDBX Keychain']" 2>/dev/null || true
    fi

    exec ${epiphany-webext}/bin/epiphany "$@"
  '';
}
