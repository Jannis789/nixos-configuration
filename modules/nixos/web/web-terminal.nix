# web-terminal — Terminal im Browser (Hub-Dashboard-Integration)
#
# xterm.js 6.1.0-beta mit DOM-Renderer (`renderer: { prefer: 'dom' }`) —
# echtes DOM-Text-Rendering statt Canvas: kein "Bild"-Terminal, nativ
# selektierbar, browser-konsistente Glyphenmetrik. Darauf aufgesetzt:
# webterm (@gaurav-gosain/webterm, MIT) für Kitty-Graphics als DOM-Canvas-
# Overlay über dem Text-Grid, Kitty-Keyboard-Protocol und OSC-52-Clipboard. Angetrieben von einem eigenen kleinen Node-Server
# (assets/web-terminal/), auf Basis des @ghostty-web/demo-Servers (MIT),
# erweitert um tmux-gestützte
# persistente Tabs: Jeder Tab ist eine tmux-Session — Disconnect/Reload
# detachtiert nur, die Shell läuft weiter und wird beim Re-Attach per
# Full-Redraw neu gezeichnet. Persistenz ist bewusst NUR zur Laufzeit:
# ein Reboot räumt alle Sessions weg (KillMode des Services + tmux-Server
# lebt in der Service-Cgroup).
#
# Der Dienst lauscht nur auf 127.0.0.1 und wird von nginx unter /terminal/
# hinter Authelia-SSO exponiert (auth_request + WebSocket-Proxying). Die
# /ws-Authifikation des Servers (Same-Origin-Token) ist Defense-in-Depth
# gegen Cross-Origin-WebSocket-Hijacking.
#
# Nerd Font: JetBrainsMono Nerd Font wird als Webfont aus dem nixpkgs-Paket
# nerd-fonts.jetbrains-mono via nginx aus dem Store ausgeliefert und vor dem
# ersten Canvas-Render im Frontend geladen — Glyphenbreite und Nerd-Icons
# stimmen also garantiert, unabhängig von lokal installierten Fonts.
{
  config,
  lib,
  pkgs,
  ...
}@args:

let
  cfg = config.services.web-terminal;

  # --- npm-Tarballs (pinned) ---
  # Server-Seite: ws + node-pty (NAPI-Prebuild). Das komplette Frontend
  # (webterm-Standalone mit xterm.js 6.1.0-beta, Kitty-Overlay etc.) kommt
  # als gepinnte Build-Artefakte aus assets/web-terminal/vendor/.
  ws = pkgs.fetchurl {
    url = "https://registry.npmjs.org/ws/-/ws-8.23.1.tgz";
    hash = "sha256-hiNujDzE/S0TbUE2cO+1sQXr3fval18RQ7iwQp1YSt4=";
  };
  nodePty = pkgs.fetchurl {
    url = "https://registry.npmjs.org/@lydell/node-pty/-/node-pty-1.2.0-beta.18.tgz";
    hash = "sha256-SLU7iOjuRNRrX7acuB2G9MQWVQCvTG+6lrnJSyDfE2I=";
  };
  nodePtyLinux = pkgs.fetchurl {
    url = "https://registry.npmjs.org/@lydell/node-pty-linux-x64/-/node-pty-linux-x64-1.2.0-beta.18.tgz";
    hash = "sha256-GUz01ZgvmO9VaZEVd/FFdorrKz0Way5+bk0iLOI1mns=";
  };

  # --- Login-Shell für die Tabs: NixOS-Guards entfernen ------------------
  # tmux setzt die Pane-Umgebung aus der Server-Umgebung (GNOME-Session,
  # dort steht __NIXOS_SET_ENVIRONMENT_DONE=1) plus der Client-Umgebung
  # (dieser Service — nur die Runtime-PATH des Wrappers). Die Login-Shell
  # erbt den Guard also vom tmux-Server, /etc/profile lässt set-environment
  # aus ("if [ -z \"$__NIXOS_SET_ENVIRONMENT_DONE\" ]") und PATH bleibt die
  # Service-PATH: kein awk, kein atuin/fastfetch/heron (2026-12-06).
  # Der Wrapper entfernt die Guards unmittelbar vor dem exec der Login-
  # Shell — danach baut /etc/profile PATH wieder vollständig auf. Das ist
  # auch der Grund, warum hier kein env -u im Service reicht: tmux fügt die
  # Variablen erst beim Pane-Start wieder hinzu.
  loginShell = pkgs.writeShellScript "webterm-login-shell" ''
    exec ${pkgs.coreutils}/bin/env \
      -u __NIXOS_SET_ENVIRONMENT_DONE \
      -u __HM_SESS_VARS_SOURCED \
      -u __ETC_PROFILE_DONE \
      ${cfg.shell} "$@"
  '';

  # --- App: server.mjs + index.html + fertige node_modules ---
  # node_modules liegt neben server.mjs (ESM ignoriert NODE_PATH); die
  # node_modules liegt neben server.mjs (ESM-Auflösung); nur ws (pure JS)
  # und node-pty (NAPI-Prebuild). Das Frontend kommt komplett aus vendor/.
  webTerminalApp = pkgs.stdenv.mkDerivation {
    pname = "web-terminal";
    version = "1.1.1";
    src = ../../../assets/web-terminal;

    nativeBuildInputs = [ pkgs.makeWrapper ];

    installPhase = ''
      runHook preInstall

      share=$out/share/web-terminal
      mkdir -p "$share/node_modules/@lydell"

      cp server.mjs index.html "$share/"
      # Gepinnte Frontend-Artefakte (webterm-Standalone-IIFE + xterm.css):
      # liefert der Server direkt aus $share/vendor/ aus.
      cp -r vendor "$share/vendor"

      unpack() { # <tarball> <target-dir>
        local tmp=$(mktemp -d)
        tar xzf "$1" -C "$tmp" --strip-components=1
        mv "$tmp" "$2"
      }
      unpack "${ws}" "$share/node_modules/ws"
      unpack "${nodePty}" "$share/node_modules/@lydell/node-pty"
      unpack "${nodePtyLinux}" "$share/node_modules/@lydell/node-pty-linux-x64"

      chmod -R u+w "$share"
      mkdir -p "$out/bin"
      makeWrapper "${pkgs.nodejs}/bin/node" "$out/bin/web-terminal" \
        --add-flags "$share/server.mjs" \
        --set WEBTERM_PORT ${toString cfg.port} \
        --set WEBTERM_HOST 127.0.0.1 \
        --set WEBTERM_SHELL ${loginShell} \
        --set WEBTERM_TMUX_PREFIX ${cfg.tmuxPrefix} \
        --set GHOSTTY_ALLOWED_HOSTS ${lib.concatStringsSep "," cfg.allowedHosts} \
        --prefix PATH : "${lib.makeBinPath [ pkgs.tmux ]}" \
        --set LD_LIBRARY_PATH "${
          lib.makeLibraryPath [
            pkgs.stdenv.cc.cc
            pkgs.glibc
          ]
        }"

      runHook postInstall
    '';

    meta = {
      description = "Web-Terminal mit xterm.js (DOM-Renderer) und tmux-persistenten Tabs";
      license = lib.licenses.mit;
    };
  };

  nerdFontDir = "${pkgs.nerd-fonts.jetbrains-mono}/share/fonts/truetype/NerdFonts/JetBrainsMono";
in
{
  options.services.web-terminal = {
    enable = lib.mkEnableOption "web-terminal — Ghostty-Emulator im Browser mit tmux-persistenten Tabs";

    port = lib.mkOption {
      type = lib.types.port;
      default = 8765;
      description = "Loopback-Port des Node-Servers (nginx proxyt /terminal/ darauf).";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "jannis";
      description = "Benutzer, dessen Shell/HOME die Tabs laufen.";
    };

    shell = lib.mkOption {
      type = lib.types.path;
      default = lib.getExe pkgs.bashInteractive;
      description = "Login-Shell für neue Tabs (wird als <shell> -l gestartet).";
    };

    tmuxPrefix = lib.mkOption {
      type = lib.types.str;
      default = "webterm";
      description = "Präfix der tmux-Sessions (webterm-<id>-<name>).";
    };

    maxTabs = lib.mkOption {
      type = lib.types.ints.positive;
      default = 32;
      description = "Obergrenze gleichzeitiger Tabs.";
    };

    allowedHosts = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "jannis.nix-dev.link" ];
      description = "Hostnames, für deren Origin/Host der Server /api/token und /ws beantwortet.";
    };

    vhost = lib.mkOption {
      type = lib.types.str;
      default = "jannis.nix-dev.link";
      description = "nginx-vHost, unter dem /terminal/ exponiert wird.";
    };
  };

  config = lib.mkMerge [
    # Host-spezifisches Modul: aktiviert sich selbst (Repo-Konvention, wie
    # cockpit.nix), bleibt aber per `services.web-terminal.enable = false`
    # abschaltbar. AUSSERHALB von mkIf — sonst bleibt enable für immer false.
    { services.web-terminal.enable = lib.mkDefault true; }

    (lib.mkIf cfg.enable {
      environment.systemPackages = [
        # Service-Binary als CLI verfügbar (z. B. zum lokalen Debuggen).
        webTerminalApp
        pkgs.nerd-fonts.jetbrains-mono
      ];

      systemd.services.web-terminal = {
        description = "web-terminal — Ghostty-Emulator im Browser (tmux-persistente Tabs)";
        wantedBy = [ "multi-user.target" ];
        after = [ "network.target" ];

        environment = {
          WEBTERM_MAX_TABS = toString cfg.maxTabs;
          # Login-Shells brauchen SHELL als Fallback für tmux default-shell.
          SHELL = cfg.shell;
        };

        serviceConfig = {
          Type = "simple";
          User = cfg.user;
          ExecStart = "${webTerminalApp}/bin/web-terminal";
          Restart = "on-failure";
          RestartSec = 3;
          # pty-Zugriff für node-pty (openpty) braucht nichts Besonderes.
          # Kein ProtectHome/PrivateTmp: die Shell in den Tabs soll voll
          # arbeiten können (HOME rw, geteiltes /tmp).
          # Kein NoNewPrivileges/RestrictSUIDSGID: sudo (setuid root) muss in
          # den Terminal-Sessions funktionieren — beide Flags vererben sich auf
          # alle Kinder dieser Cgroup (tmux-Server + Shells) und würden sudo
          # mit "no new privileges flag is set" blockieren. ProtectSystem=full
          # bleibt: /usr, /etc, /boot RO reicht sudo (Timestamps liegen in /var).
          ProtectSystem = "full";
        };
      };

      services.nginx.virtualHosts."${cfg.vhost}".locations = {
        # Node-Server inkl. WebSocket — Präfix-Strippen per proxyPass mit
        # Slash (wie bei /cockpit/). auth_request gilt auch für WS-Upgrades.
        "/terminal/" = {
          proxyPass = "http://127.0.0.1:${toString cfg.port}/";
          proxyWebsockets = true;
          extraConfig = ''
            auth_request /authelia-verify;
            auth_request_set $user $upstream_http_remote_user;
            auth_request_set $email $upstream_http_remote_email;
            proxy_set_header Remote-User $user;
            proxy_set_header Remote-Email $email;
            error_page 401 =302 https://$host/authelia/;
            proxy_buffering off;
            proxy_read_timeout 3600s;
            proxy_send_timeout 3600s;
          '';
        };
        "= /terminal".return = "302 /terminal/";

        # Nerd Font aus dem Store — identische Glyphen für alle Clients.
        "/terminal/fonts/" = {
          alias = "${nerdFontDir}/";
          extraConfig = ''
            add_header Cache-Control "public, max-age=604800";
          '';
        };
      };
    })
  ];
}
