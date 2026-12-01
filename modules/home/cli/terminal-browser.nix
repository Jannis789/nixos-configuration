# terminal-browser nach dem tmux-Substrat-Umbau: Der D-Bus/GAction-
# Workaround (terminal-browser-split, ~200 Zeilen) ist ENTFERNT — Ghostty
# startet jede Tab-Surface in tmux (modules/home/gui/ghostty.nix), das CLI
# erkennt $TMUX selbst und spaltet nativ über seinen tmux-Adapter. Was
# bleibt: das Paket, tb als Zero-Latency-Einstieg (Kontext-Erkennung +
# Platzierung in EINEM Shell-Aufruf), tb-open für TTY-freie Shells und die
# gepatchten Skill-Kopien.
{
  config,
  lib,
  pkgs,
  ...
}@args:

let
  cfg = config.programs.terminal-browser;

  variants = {
    claude = "default";
    codex = "codex";
    cursor = "default";
    gemini = "default";
  };

  flakePkg = args.terminalBrowserPkg or null;

  skillNote = pkgs.writeText "terminal-browser-skill-note.md" ''
    ## NixOS (Host jannis): tmux ist das Substrat — `open --split` nativ

    Auf diesem Host startet jede Ghostty-Tab-Surface sofort in tmux
    (modules/home/gui/ghostty.nix, Sessions g0, g1, …), und das Web-Terminal
    (/terminal) war schon immer tmux. `$TMUX` ist deshalb in jeder
    interaktiven Shell gesetzt — `terminal-browser` erkennt tmux selbst:

    `terminal-browser open <url>` öffnet den Browser im aktuellen Pane,
    `terminal-browser open <url> --split right|left|down|up` (+ `--size
    0.2`–`0.95`) spaltet das aktuelle Fenster mit dem tmux-Adapter.
    kitty-Graphics laufen über tmux allow-passthrough (Default in der
    tmux.conf, das CLI setzt sie zusätzlich pro Pane).

    Kein TTY (Agent-Shells wie goose `shell` außerhalb von tmux): Dort
    scheitert `open` an der Pane-Erkennung — `tb-open <url>` öffnet
    stattdessen ein neues Ghostty-Fenster mit dem Browser (nur auf der
    grafischen Session sinnvoll). Über SSH: erst in eine tmux-Session
    (`tmux new -A -s ssh`) und dann `open --split` — der tmux-Adapter
    funktioniert identisch, kein Ghostty-Vorfahre nötig.

    Steuerung wie gehabt: `terminal-browser ls --all --json` für den
    browser key, dann `terminal-browser action --browser <key> --
    snapshot|click|fill|eval`. Im Web-Terminal startet der Browser in
    einem eigenen Tab — `tb` legt ihn per `POST /api/tabs` an und
    aktiviert ihn direkt per `POST /api/tabs/<id>/activate`: Das Frontend
    switched per WS-Broadcast sofort dorthin, das Attach-Gate-Kommando
    läuft also ohne Nutzerklick. Das Gate selbst bleibt (Grafik-Frames
    erreichen nur Clients, die bereits attached sind); der Browser hat
    nach dem Tab-Wechsel aber 1–3 s Anlaufzeit.

    Agent-Loop im Web-Terminal-Flow: Vor dem ersten `terminal-browser
    action` entweder `tb --wait <url>` verwenden oder `terminal-browser
    ls --all --json` pollen, bis ein Browser-Key auftaucht — sonst
    schlägt der erste Action-Aufruf mit „no terminal browsers running“
    fehl.

    Nutzerpräferenz (verbindlich): Ohne explizite Anforderung IMMER `tb
    <url>` — der Wrapper macht Kontext-Erkennung + Platzierung + Tab-
    Aktivierung nativ (webterm → neuer Tab via /api/tabs + /activate,
    sonst adaptiver Split rechts/unten), null Latenz, keine Einzeiler-
    Komposition im Agenten. Direkt-Eingriff nur bei explizitem Nutzerwunsch
    („Tab“/„Split“): `curl -s 127.0.0.1:8765/api/tabs -d '{"name":"browser",
    "command":"terminal-browser open <URL>"}'` (+ `POST /api/tabs/<id>/
    activate`) bzw. `terminal-browser open <URL> --split right|down`.
    API-Fakten (127.0.0.1:8765, localhost): `GET/POST /api/tabs` (command
    attach-gated), `POST /api/tabs/<id>/activate` (Fokus-Broadcast an alle
    Clients), `DELETE /api/tabs/<id>`, `PATCH /api/tabs/<id>` — STRICTLY
    rename-only (name 1–40 Zeichen [A-Za-z0-9_-], sonst 400; es gibt kein
    Feld „active“!). Kurzrezepte: Skill `ai-terminal-shim`.

    In goose erscheint der Skill im System-Prompt mit Name + description-
    1-Zeiler; geladen wird er mit `load_skill(name: "terminal-browser")` —
    `load()` listet nur Recipes/Agents, KEINE Skills.
  '';

  # Kurzer Host-Anhang für die description — die Langversion (tmux-Substrat,
  # TTY-freie Shells, SSH) lebt im Skill-Body (skillNote).
  hostDescriptionLine = " IMPORTANT on this NixOS host: tmux is the terminal substrate everywhere (every Ghostty tab and /terminal) — open the browser with `tb <url>` (zero-latency wrapper implementing the user preference: webterm → new, instantly activated tab — browser starts without a click; use `tb --wait <url>` before acting, else adaptive split right/down); TTY-less shells use tb-open <url>.";

  # Über writeText + $(cat) statt direkter Interpolation: Der Text enthält
  # Backticks — in awk -v tail="…${hostDescriptionLine}…" hätte die Shell
  # `tb <url>` als Command-Substitution ausgeführt und den Text geschluckt.
  hostDescriptionTail = pkgs.writeText "terminal-browser-host-tail.txt" hostDescriptionLine;

  patchedSkill =
    { variant }:
    pkgs.runCommand "terminal-browser-skill-${variant}-patched" { } ''
      mkdir -p "$out"
      cp -r "${cfg.package}/lib/terminal-browser/skills/${variant}/terminal-browser"/. "$out/"
      chmod -R u+w "$out"

      # 1) description als YAML-Folded-Block-Skalar neu schreiben: Der
      #    Upstream-Plain-Scalar verträgt die Host-Hinweise nicht — Kolons
      #    wie "host: agent shells" / "goose: load" brechen das Frontmatter
      #    und goose verwirft den Skill STILL (gemessen 1.55.0: load_skill
      #    meldete "not found", obwohl ~/.agents/skills/terminal-browser
      #    existierte und solid aus demselben Verzeichnis geladen wurde).
      #    Ein Block-Skalar (>-) ist gegen beliebigen Text immun.
      awk -v tail="$(cat ${hostDescriptionTail})" '
        /^description: / {
          sub(/^description: */, "")
          print "description: >-"
          print "  " $0 tail
          next
        }
        { print }
      ' "$out/SKILL.md" > "$out/SKILL.md.new" && mv "$out/SKILL.md.new" "$out/SKILL.md"

      # 2) Lang-Note (tmux-Substrat, TTY-freie Shells, SSH, goose-Lade-
      #    Hinweis) direkt nach dem Frontmatter einfügen.
      awk -v note="$(cat ${skillNote})" '
        { print }
        $0 == "---" { c++; if (c == 2 && !done) { print ""; print note; done = 1 } }
      ' "$out/SKILL.md" > "$out/SKILL.md.new" && mv "$out/SKILL.md.new" "$out/SKILL.md"
    '';
in
{
  options.programs.terminal-browser = {
    enable = lib.mkEnableOption "terminal-browser — Browser im Terminal mit Agent-Skill-Links";

    package = lib.mkOption {
      type = lib.types.package;
      default = if flakePkg != null then flakePkg else pkgs.local.terminal-browser;
      defaultText = lib.literalExpression "pkgs.local.terminal-browser";
      description = "terminal-browser-Paket (Upstream-Tarball, siehe terminal-browser-Flake).";
    };

    agents = lib.mkOption {
      type = lib.types.listOf (lib.types.enum (lib.attrNames variants));
      default = [
        "claude"
        "codex"
        "gemini"
      ];
      description = "Agenten, deren skills/terminal-browser zusätzlich gelinkt wird.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      cfg.package

      # tb — der Standard-Einstieg für Agenten UND Menschen: Kontext-
      # Erkennung + Platzierung in einem Shell-Aufruf (statt LLM-Einzeiler,
      # deren Komposition im goose-Loop >45 s brauchte). webterm-Session →
      # neuer Tab (Attach-Gate, Browser startet beim Öffnen), andere tmux-
      # Session → adaptiver Split (hohes Fenster unten, sonst rechts),
      # kein $TMUX → Fehler mit Verweis auf tb-open.
      (pkgs.writeShellApplication {
        name = "tb";
        runtimeInputs = [
          pkgs.tmux
          pkgs.curl
          cfg.package
        ];
        text = ''
          wait=0
          url=""
          rest=()
          while [ "$#" -gt 0 ]; do
            case "$1" in
              -h | --help)
                echo "usage: tb [--wait] [URL] — terminal-browser am richtigen Ort öffnen"
                echo "  tmux + Session webterm-* → neuer Web-Terminal-Tab, sofort aktiviert (Browser startet direkt)"
                echo "  tmux + andere Session    → adaptiver Split (hohes Fenster unten, sonst rechts)"
                echo "  kein tmux (TTY-frei)     → Fehler, tb-open verwenden"
                echo "  --wait                   → blockieren, bis der Browser läuft (für Agenten, max 30 s)"
                exit 0
                ;;
              --wait)
                wait=1
                shift
                ;;
              -*)
                echo "tb: unbekannte Option $1 — tb nimmt [--wait] [URL], Details: tb --help" >&2
                exit 64
                ;;
              *)
                rest+=("$1")
                shift
                ;;
            esac
          done
          [ "''${#rest[@]}" -gt 0 ] && url="''${rest[0]}"

          if [ -z "''${TMUX:-}" ]; then
            echo "tb: kein tmux (TTY-freie Shell) — nutze: tb-open $url" >&2
            exit 1
          fi

          # Blockiert bis zu 30 s, bis terminal-browser einen laufenden
          # Browser meldet (Agent-Flow: der erste action-Aufruf geht nicht
          # mit „no terminal browsers running“ leer).
          wait_for_browser() {
            i=0
            while [ "$i" -lt 60 ]; do
              if terminal-browser ls --all --json 2>/dev/null | grep -q '"tabs"'; then
                echo "tb: Browser läuft"
                return 0
              fi
              sleep 0.5
              i=$((i + 1))
            done
            echo "tb: --wait-Timeout nach 30 s — kein Browser erschienen" >&2
            return 1
          }

          sess="$(tmux display-message -p '#{session_name}')"

          case "$sess" in
            webterm-*)
              case "$url" in
                *"'"* | *'"'* | *\\*)
                  echo "tb: URL mit Quote/Backslash nicht unterstützt — direkt curl verwenden" >&2
                  exit 1
                  ;;
              esac
              cmd="terminal-browser open"
              [ -n "$url" ] && cmd="terminal-browser open '$url'"
              resp="$(curl -sS --max-time 5 -X POST 127.0.0.1:8765/api/tabs \
                -H 'Content-Type: application/json' \
                -d "{\"name\":\"browser\",\"command\":\"$cmd\"}")"
              case "$resp" in
                *'"id"'*)
                  echo "$resp"
                  # Tab sofort aktivieren — das Frontend switched per WS-
                  # Broadcast dorthin, das Attach-Gate-Kommando startet
                  # ohne Nutzerklick (activate ist best-effort: alter
                  # Server ohne Endpoint → Hint als Fallback).
                  id=""
                  [[ "$resp" =~ \"id\":\"([a-z0-9]{6})\" ]] && id="''${BASH_REMATCH[1]}"
                  act=""
                  case "$id" in
                    ??????)
                      act="$(curl -sS --max-time 5 -X POST "127.0.0.1:8765/api/tabs/$id/activate" -d '{}' 2>/dev/null || true)"
                      ;;
                  esac
                  case "$act" in
                    *'"id"'*)
                      echo "→ Tab erstellt + aktiviert — Browser startet sofort"
                      ;;
                    *)
                      echo "→ Tab in der Web-Terminal-Leiste öffnen (Browser startet beim Anzeigen)"
                      ;;
                  esac
                  [ "$wait" -eq 1 ] && wait_for_browser
                  ;;
                *)
                  echo "tb: Web-Terminal-API ohne id: $resp" >&2
                  exit 1
                  ;;
              esac
              ;;
            *)
              if [ "$(tmux display-message -p '#{window_height}')" -gt "$(tmux display-message -p '#{window_width}')" ]; then
                d=down
              else
                d=right
              fi
              if [ "$wait" -eq 1 ]; then
                if [ "''${#rest[@]}" -eq 0 ]; then
                  terminal-browser open --split "$d"
                else
                  terminal-browser open --split "$d" "''${rest[@]}"
                fi
                wait_for_browser
              else
                if [ "''${#rest[@]}" -eq 0 ]; then
                  exec terminal-browser open --split "$d"
                else
                  exec terminal-browser open --split "$d" "''${rest[@]}"
                fi
              fi
              ;;
          esac
        '';
      })

      # Öffnet ein NEUES Ghostty-Fenster mit dem Browser — für Shells ohne
      # TTY (Agent-Shells außerhalb von tmux), wo `open` die Pane-Erkennung
      # nicht schafft.
      (pkgs.writeShellApplication {
        name = "tb-open";
        runtimeInputs = [ pkgs.ghostty ];
        text = ''
          exec ghostty -e terminal-browser open "$@"
        '';
      })
    ];

    # Skill-Links: generischer Ort (goose & co) plus die optionalen
    # Agent-Verzeichnisse mit ihrer jeweiligen Variante — jeweils als
    # gepatchte Kopie mit dem tmux-Substrat-Abschnitt.
    home.file = lib.mkMerge (
      [
        {
          # goose liest den generischen Ort ~/.agents/skills — bekommt als
          # einzige Kopie den goose-Ladehinweis in der description.
          ".agents/skills/terminal-browser".source = patchedSkill { variant = "default"; };
        }
      ]
      ++ map (agent: {
        ".${agent}/skills/terminal-browser".source = patchedSkill {
          variant = variants.${agent};
        };
      }) cfg.agents
    );

    # setup-Marker nachziehen (Format: "<VERSION> <dist-root>"): Sonst läuft
    # ensureSetup() bei jedem CLI-Aufruf, hängt die HM-Links neu ein und editiert
    # Editor-Settings imperativ. Dist-Root ist, was bin/terminal-browser selbst
    # exportiert: dirname(bin)/.. = ${pkg}/lib/terminal-browser.
    home.activation.terminalBrowserSetupMarker = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      mkdir -p "$HOME/.local/state/terminal-browser"
      printf '%s %s\n' \
        "$(cat "${cfg.package}/lib/terminal-browser/VERSION")" \
        "${cfg.package}/lib/terminal-browser" \
        > "$HOME/.local/state/terminal-browser/setup-version"
    '';
  };
}
