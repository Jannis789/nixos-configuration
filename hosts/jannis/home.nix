{
  secrets,
  pkgs,
  betterfox,
  lib,
  config,
  ...
}:
let
  # Firefox Dev Edition: deklarativer DEV-Browser für kdbx-keychain.
  # Release-Firefox lehnt unsignde XPIs ab (auch per Policy — empirisch
  # ERROR_SIGNEDSTATE_REQUIRED, Nov 2026). Dev Edition erlaubt sie, braucht
  # aber das explizite pref (extraPrefs); die Policy installiert die XPI aus
  # dem Workspace-Build neu, sobald sich die Datei ändert. Dev-Loop:
  #   kdbx-workspace: scripts/dev-install.sh  →  firefox-devedition neu starten
  # Bewusst NICHT über programs.firefox — Release-Browser und -Profil bleiben
  # unangetastet. Produktion (signierte XPI via AMO) siehe unten.
  # Native-Messaging-Host (ADR-010): liefert das agenix-Keyfile zur Unlock-Zeit.
  kdbxNmh = pkgs.callPackage ../../packages/kdbx-keychain-keyfile-host.nix { };

  # Signierte XPI (AMO unlisted) aus dem GitHub-Release des Extension-Repos
  # (rolling Tag `release`) statt Vendor-Kopie im nixos-Repo. Hash gepinnt:
  # neues Release → URL (Dateiname trägt die Version) + Hash hier anfassen.
  kdbxXpi = pkgs.fetchurl {
    url = "https://github.com/Jannis789/kdbx-keychain-extension/releases/download/release/kdbx-keychain-0.1.7-firefox.xpi";
    hash = "sha256-6lsjfOO2J408kvRsq+6ERKh32hYAbx2S5FYkevOKygw=";
  };

  firefox-dev-edition = pkgs.firefox-devedition.override {
    extraPrefs = ''
      pref("xpinstall.signatures.required", false);
    '';
    nativeMessagingHosts = [ kdbxNmh ];
    extraPolicies = {
      ExtensionSettings = {
        "kdbx-keychain@nix-dev.link" = {
          installation_mode = "force_installed";
          install_url = "file://${config.home.homeDirectory}/workspace/kdbx-keychain-extension/packages/extension/dist/firefox/kdbx-keychain-dev.xpi";
        };
      };
    };
  };

  # Starter mit dediziertem Profil: home-manager symlinkt ~/.mozilla/firefox/
  # profiles.ini in den Read-Only-Store — Dev Edition kann dort ihr eigenes
  # Profil nicht registrieren ("profile cannot be loaded"). --profile umgeht
  # die Profilmanager-INI komplett; die Extension-Policy kommt aus dem
  # Wrapper-Distribution-Dir und greift unverändert.
  firefox-dev = pkgs.writeShellScriptBin "firefox-dev" ''
    mkdir -p "$HOME/.config/kdbx-dev-firefox/profile"
    exec ${firefox-dev-edition}/bin/firefox-devedition \
      --profile "$HOME/.config/kdbx-dev-firefox/profile" "$@"
  '';
in
{
  home.username = "jannis";
  home.homeDirectory = "/home/jannis";
  home.stateVersion = "26.11";

  imports = [
    ../../modules/atuin.nix
    ../../modules/font.nix
    ../../modules/theme.nix
    ../../modules/gnome
    ../../modules/goose.nix
    ../../modules/heron.nix
    ../../modules/solid-skills.nix
    ../../modules/ssh.nix
    ../../modules/starship.nix
    ../../modules/terminal-browser.nix
    ../../modules/vscode-insiders.nix
    ../../modules/workspace.nix
    # kdbx-keychain: Dropbox ↔ lokale Kopie (rclone bisync), siehe ~/Cloud/kdbx-keychain
    ../../modules/rclone-kdbx.nix
  ];

  # ── kdbx-keychain: deklarative Verknüpfungen ──────────────────────────────
  # rclone-Creds leben im agenix-Secret (kein Klartext in $HOME). Der Symlink
  # macht die Config für manuelle rclone-Aufrufe lesbar; der bisync-Service
  # nutzt den agenix-Pfad direkt (siehe modules/rclone-kdbx.nix).
  systemd.user.tmpfiles.rules = [
    "L+ %h/.config/rclone/rclone.conf - - - - /run/agenix/rclone-kdbx-conf"
    "L+ %h/.local/share/kdbx-keychain/export.key - - - - /run/agenix/kdbx-export-key.key"
  ];

  # GNOME Secrets öffnet beim Login den echten Tresor („always open“ ab
  # Anmeldung, ADR-004: Master-Passwort + Keyfile-Auswahl pro Session).
  # Dateipfad = rclone-Spiegel von dropbox:Apps/KeeWeb/ (modules/rclone-kdbx.nix).
  xdg.configFile."autostart/kdbx-secrets.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Secrets (kdbx-keychain)
    Exec=${pkgs.gnome-secrets}/bin/secrets /home/jannis/Cloud/KeeWeb/export.kdbx
    Icon=org.gnome.World.Secrets
    Terminal=false
    NoDisplay=true
    X-GNOME-Autostart-enabled=true
  '';

  # GNOME Secrets deklarativ: echten Tresor + Keyfile verknüpfen.
  # Wertformat laut gsecrets-Quelle (config_manager.py + provider/file_provider.py):
  #   last-used-key-provider = { <db-uri>: <json "{FileProvider: {url: <keyfile-uri>}}> }
  #   remember-composite-key = true → Unlock-Dialog stellt das Keyfile automatisch ein
  # (nur das Keyfile wird vorgeladen — das Master-Passwort bleibt naturgemäß manuell).
  dconf.settings."org/gnome/World/Secrets" = {
    last-opened-database = "file:///home/jannis/Cloud/KeeWeb/export.kdbx";
    last-opened-list = [ "file:///home/jannis/Cloud/KeeWeb/export.kdbx" ];
    remember-composite-key = true;
    remember-unlock-method = true;
    last-used-key-provider = builtins.toJSON {
      "file:///home/jannis/Cloud/KeeWeb/export.kdbx" = builtins.toJSON {
        # Plain-Path (kein file://) — exakt das Format, das gsecrets selbst schreibt;
        # Quelle = agenix-Deployment (siehe tmpfiles-Regel oben), nicht die bisync-Kopie
        FileProvider.url = "/home/jannis/.local/share/kdbx-keychain/export.key";
      };
    };
  };

  programs.bash.enable = true;

  # Firefox: KDBX-Keychain per Enterprise-Policy (deklarativ statt
  # about:debugging-Gefrickel). Firefox-Release installiert KEINE unsignden
  # XPIs per Policy (ERROR_SIGNEDSTATE_REQUIRED) — die signierte XPI kommt
  # gepinnt aus dem GitHub-Release (kdbxXpi oben), der pathExists-Gate für
  # die alte Vendor-Kopie im Repo ist damit entfallen.
  # allowed_permissions grantet optional_host_permissions (<all_urls>)
  # deklarativ — kein manuelles Permission-Toggling in about:addons.
  programs.firefox = {
    enable = true;
    # NMH-Manifest auch im Release-Firefox registrieren (inert, solange die
    # Extension dort nicht installiert ist — schadet nicht, hilft später).
    package = pkgs.firefox.override {
      nativeMessagingHosts = [ kdbxNmh ];
    };
    policies = {
      ExtensionSettings = {
        "kdbx-keychain@nix-dev.link" = {
          installation_mode = "force_installed";
          install_url = "file://${kdbxXpi}";
          allowed_permissions = [ "<all_urls>" ];
        };
      };
    };
    profiles."default" = {
      extraConfig = builtins.readFile "${betterfox}/user.js" + ''

        /* Stylix-/Theme-Prefs nachziehen (Firefox-GNOME-Theme + base16) */
        user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
        user_pref("svg.context-properties.content.enabled", true);
      '';
    };
    configPath = ".mozilla/firefox";
  };

  programs.bash.initExtra = ''
    unset __HM_SESS_VARS_SOURCED
    . "$HOME/.local/state/home-manager/gcroots/current-home/home-path/etc/profile.d/hm-session-vars.sh"
    if [ -r /run/agenix/api-keys-env ]; then . /run/agenix/api-keys-env; fi
    fastfetch
  '';

  programs.vscode-insiders = {
    enable = true;
    serveWeb = {
      enable = true;
      defaultFolder = "/home/jannis/workspace";
    };
  };

  programs.terminal-browser.enable = true;

  programs.git = {
    enable = true;
    settings.user = {
      name = "jannis";
      email = "jannis@nix-dev.link";
    };
  };

  home.file.".ssh/authorized_keys".text = secrets.SSH_KEYS.lannitz.public + "\n";

  # Chrome/Chromium: NMH-Manifest deklarativ (Firefox bekommt es über die
  # wrapper-Option nativeMessagingHosts, siehe oben).
  # Chrome-Verzeichnisse: eigenes Manifest MIT allowed_origins (Chrome braucht es;
  # Firefox' Manifest darf es NICHT haben — siehe Paketkommentar, empirisch FF 161).
  home.file.".config/google-chrome/NativeMessagingHosts/kdbx_keychain_keyfile.json".source =
    "${kdbxNmh}/share/native-messaging-hosts/chrome/kdbx_keychain_keyfile.json";
  home.file.".config/chromium/NativeMessagingHosts/kdbx_keychain_keyfile.json".source =
    "${kdbxNmh}/share/native-messaging-hosts/chrome/kdbx_keychain_keyfile.json";
  # Helium (Chromium-Fork, eigenes Config-Dir ~/.config/net.imput.helium):
  # ohne Manifest schlägt der Keyfile-Prefill still fehl — Unlock müsste dann
  # die Keyfile-Datei jedes Mal von Hand wählen.
  home.file.".config/net.imput.helium/NativeMessagingHosts/kdbx_keychain_keyfile.json".source =
    "${kdbxNmh}/share/native-messaging-hosts/chrome/kdbx_keychain_keyfile.json";

  # ADR-012: Dropbox-App-Credentials als Host-Deploy für die Extension.
  # Firefox liest chrome.storage.managed aus ~/.mozilla/managed-storage/
  # <extension-id>.json — aber NICHT als reines Daten-JSON: die Datei ist ein
  # Native-Manifest (toolkit/modules/NativeManifests.sys.mjs) der Form
  # {name, description, type: "storage", data: {...}}. Der name MUSS der
  # Extension-ID entsprechen, sonst wird die Datei still verworfen.
  # Lazy per Activation (jeder Switch): pro Key nur ergänzen, wenn er dort
  # noch fehlt — bestehende Werte bleiben stehen.
  # Quelle ist die bestehende dropbox-keychain-env (kein neues age-Secret).
  home.activation.kdbxKeychainManagedStorage = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    ENV_FILE=/run/agenix/dropbox-keychain-env
    OUT_DIR=$HOME/.mozilla/managed-storage
    OUT_FILE=$OUT_DIR/kdbx-keychain@nix-dev.link.json
    mkdir -p "$OUT_DIR"
    if [[ -r "$ENV_FILE" ]]; then
      # shellcheck disable=SC1090
      source "$ENV_FILE"
      NEW=$(${pkgs.jq}/bin/jq -n \
        --arg appKey "''${DROPBOX_APP_KEY:-}" \
        --arg appSecret "''${DROPBOX_APP_SECRET:-}" \
        --arg refreshToken "''${DROPBOX_REFRESH_TOKEN:-}" \
        --arg remotePath "''${DEFAULT_REMOTE_PATH:-}" \
        '{name: "kdbx-keychain@nix-dev.link",
          description: "KDBX Keychain — Host-Deploy der Credentials (ADR-012)",
          type: "storage",
          data: {appKey: $appKey, appSecret: $appSecret,
                 refreshToken: $refreshToken, remotePath: $remotePath}}')
      # Lazy: bestehende nicht-leere data-Keys gewinnen, fehlende werden
      # ergänzt; alles außerhalb von data kommt aus dem Manifest-Gerüst.
      if [[ -f "$OUT_FILE" ]] && ${pkgs.jq}/bin/jq -e '.data' "$OUT_FILE" >/dev/null 2>&1; then
        ${pkgs.jq}/bin/jq -n \
          --argjson old "$(cat "$OUT_FILE")" \
          --argjson new "$NEW" \
          '$old + {data: (($old.data // {}) + ($new.data | with_entries(select((.value | length) > 0 and ((($old.data // {})[.key] // "") == "")))))}' \
          > "$OUT_FILE"
      else
        printf '%s\n' "$NEW" > "$OUT_FILE"
      fi
      chmod 600 "$OUT_FILE"
      # Chromium-Familie liest storage-Manifeste aus NativeMessagingHosts
      # (Firefox aus ~/.mozilla/managed-storage). Gleiche Datei, gleiche
      # Extension-ID — der gepinnte Key macht sie in Chrome/Helium identisch.
      # Ohne diesen Seed fällt Chromium auf den Build-Default zurück
      # (remotePath=/kdbx-keychain/test.kdbx) und lädt die falsche Datei
      # (empirisch 28.11.2026: Helium → test.kdbx im Cache → InvalidKey).
      for D in "$HOME/.config/google-chrome/NativeMessagingHosts" \
               "$HOME/.config/chromium/NativeMessagingHosts" \
               "$HOME/.config/net.imput.helium/NativeMessagingHosts"; do
        mkdir -p "$D"
        cp "$OUT_FILE" "$D/kdbx-keychain@nix-dev.link.json"
        chmod 600 "$D/kdbx-keychain@nix-dev.link.json"
      done
    fi
  '';

  home.packages = with pkgs; [
    firefox-dev
    ghostty
    fastfetch
    ffmpeg
    wl-clipboard
    btop
    # Agenten/Tools im Web-IDE und in der Shell erwarten ein `python3` auf dem
    # PATH. Nix statt uv-Installer (astral.sh legt unverwaltete Binaries in
    # ~/.local/bin ab, das ist nicht im PATH der systemd-User-Services).
    python3
    uv
  ];

  # API-Keys kommen aus dem age-Secret "api-keys-env" und werden in
  # programs.bash.initExtra aus /run/agenix/api-keys-env gesourced.
}
