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

  skillSplitNote = pkgs.writeText "terminal-browser-skill-split-note.md" ''
    ## NixOS (Host jannis): nativer Split per `terminal-browser-split`

    Unter Ghostty/Linux kann dieses CLI selbst keine Splits öffnen (`--split`
    wirft "not supported inside ghostty on this platform" — siehe
    zenbu-labs/terminal-browser#61). Auf diesem Host ist deshalb
    `terminal-browser-split <url>` installiert: Es löst den NATIVEN
    Ghostty-Split des aktuellen Fensters per D-Bus aus (GAction
    split-down/split-right — derselbe interne Pfad wie ctrl+shift+e), ohne
    Fokus-Wechsel, ohne Tasten-Injektion, ohne neues Fenster.

    Wichtig für Agenten: Agent-Shells (z. B. goose `shell`) haben kein TTY —
    dort scheitert JEDES `terminal-browser open` mit "could not work out
    which ghostty pane you are in". `terminal-browser-split` umgeht das: Es
    bindet stdin/stdout des Browsers an die neue pts und funktioniert deshalb
    genau dort, wo `open` fehlschlägt.

    Funktioniert auch via SSH: In SSH-Sessions gibt es keinen Ghostty-Vorfahr
    — das Skript findet das laufende Ghostty dann über den Session-Bus
    (bevorzugt das fokussierte Ghostty-Fenster) und startet den Browser
    headless an der neuen pts. Läuft gar kein Ghostty, wird eins als neues
    Fenster auf der grafischen Session gestartet (`systemd-run --user`);
    ohne grafische Session gibt es eine klare Fehlermeldung. Weitere
    `open`-Optionen werden durchgereicht, z. B.
    `terminal-browser-split localhost:8080 --ssh dev@build-box`; `--split
    <dir>` legt die Split-Richtung fest (sonst adaptiv: Fenster höher als
    breit → unten, sonst → rechts).

    Danach hängt der Browser im neuen Pane; die Shell dort wird pausiert und
    nach dem Schließen des Browsers automatisch fortgesetzt. Steuerung wie
    gewohnt: `terminal-browser ls --all --json` für den browser key, dann
    `terminal-browser action --browser <key> -- snapshot|click|fill|eval`.

    In goose erscheint der Skill im System-Prompt mit Name + description-
    1-Zeiler; geladen wird er mit `load_skill(name: "terminal-browser")` —
    `load()` listet nur Recipes/Agents, KEINE Skills.
  '';

  # Kurzer Host-Anhang für die description — die Langversion (Agent-TTY-
  # Falle, SSH, Lade-Hinweis) lebt im Skill-Body (skillSplitNote).
  hostDescriptionLine = " IMPORTANT on this NixOS/Ghostty host: use terminal-browser-split <url> instead of open — native Ghostty split, works from agent shells and SSH sessions (details in the body below).";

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
      awk -v tail="${hostDescriptionLine}" '
        /^description: / {
          sub(/^description: */, "")
          print "description: >-"
          print "  " $0 tail
          next
        }
        { print }
      ' "$out/SKILL.md" > "$out/SKILL.md.new" && mv "$out/SKILL.md.new" "$out/SKILL.md"

      # 2) Lang-Note (Split, Agent-TTY, SSH, goose-Lade-Hinweis) direkt nach
      #    dem Frontmatter einfügen.
      awk -v note="$(cat ${skillSplitNote})" '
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

      # Öffnet ein NEUES Ghostty-Fenster mit dem Browser.
      (pkgs.writeShellApplication {
        name = "tb-open";
        runtimeInputs = [ pkgs.ghostty ];
        text = ''
          exec ghostty -e terminal-browser open "$@"
        '';
      })

      # Öffnet den Browser in einem NATIVEN Ghostty-Split des aktuellen
      # Fensters (D-Bus GAction split-right/split-down). Funktioniert auch
      # aus SSH-Sessions: Ohne Ghostty-Vorfahren wird das laufende Ghostty
      # über den Session-Bus gefunden (bevorzugt das fokussierte Fenster);
      # läuft gar kein Ghostty, startet es als neues Fenster auf der
      # grafischen Session (systemd-run --user). Argumente außer der URL
      # gehen an `terminal-browser open` durch (--ssh, --size, …);
      # --split <dir> legt die Split-Richtung fest.
      (pkgs.writeShellApplication {
        name = "terminal-browser-split";
        runtimeInputs = [
          cfg.package
          pkgs.coreutils
          pkgs.findutils
          pkgs.gawk
          pkgs.glib.bin
          pkgs.gnugrep
          pkgs.ghostty
          pkgs.procps
          pkgs.python3
          pkgs.systemd
          pkgs.util-linux
        ];
        text = ''
          # Argumente parsen: URL = erstes Argument ohne führendes "-",
          # alles andere an `terminal-browser open` durchreichen.
          # --split wird geschluckt und als Richtung übernommen.
          URL=""
          FORCE_DIR=""
          FWD=()
          SKIP=0
          PREV="other"
          for a in "$@"; do
            if [ "$SKIP" = 1 ]; then
              if [ "$PREV" = split ]; then FORCE_DIR="$a"; else FWD+=("$a"); fi
              SKIP=0
              continue
            fi
            case "$a" in
              --split) PREV="split"; SKIP=1 ;;
              --split=*) FORCE_DIR="''${a#--split=}" ;;
              --ssh|--size) PREV=other; SKIP=1; FWD+=("$a") ;;
              -*) FWD+=("$a") ;;
              *) if [ -z "$URL" ]; then URL="$a"; else FWD+=("$a"); fi ;;
            esac
          done
          case "$FORCE_DIR" in
            right|left|down|up) ;;
            *) FORCE_DIR="" ;;
          esac
          [ -n "$URL" ] || URL="about:blank"
          die() { echo "terminal-browser-split: $*" >&2; exit 1; }

          # Eigene pts: im Ghostty-Fenster unser Pane, per SSH die SSH-pts
          # (dort nur Größen-Fallback, kein Blocker).
          MY_TTY=$(ps -o tty= -p "$$" | tr -d ' ')
          case "$MY_TTY" in
            pts/*|/dev/pts/*) ;;
            *) die "keine pts ('$MY_TTY') — aus dem Ghostty-Fenster heraus oder per SSH aufrufen" ;;
          esac

          # 1) Ghostty als Vorfahrprozess finden (normaler Aufruf im Fenster).
          pid=$$
          GPID=""
          for _ in 1 2 3 4 5 6 7 8; do
            pid=$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ') || true
            case "$pid" in ""|0|1) break ;; esac
            if grep -aqi ghostty "/proc/$pid/cmdline" 2>/dev/null; then GPID=$pid; break; fi
          done
          SOURCE=pane
          if [ -z "$GPID" ]; then
            # 2) Kein Vorfahr (z. B. SSH-Session): laufendes Ghostty über den
            #    Session-Bus finden — bevorzugt das Fenster mit Fokus.
            SOURCE=remote
            FPID=$(gdbus call --session --dest org.gnome.Shell \
              --object-path /org/gnome/Shell/Extensions/Windows \
              --method org.gnome.Shell.Extensions.Windows.List 2>/dev/null | python3 -c "
          import sys, ast, json
          try:
            wins = json.loads(ast.literal_eval(sys.stdin.read().strip())[0])
            g = [w for w in wins if 'ghostty' in str(w.get('wm_class')).lower()]
            f = [w for w in g if w.get('focus')]
            cand = f or g
            print(cand[0]['pid'] if cand else 'none')
          except Exception:
            print('none')
          ")
            if [ -n "$FPID" ] && [ "$FPID" != none ] && grep -aqi ghostty "/proc/$FPID/cmdline" 2>/dev/null; then
              GPID=$FPID
            fi
          fi
          if [ -z "$GPID" ]; then
            # 3) Fallback: alle Bus-Peers nach einem Ghostty-Prozess scannen.
            while read -r _PEER SPID; do
              case "$SPID" in ""|-) continue ;; esac
              if grep -aqi ghostty "/proc/$SPID/cmdline" 2>/dev/null; then GPID=$SPID; break; fi
            done < <(busctl --user list --no-legend 2>/dev/null | awk '{print $1, $2}')
          fi
          if [ -z "$GPID" ]; then
            # 4) Gar kein Ghostty: als neues Fenster auf der grafischen
            #    Session starten — der User-Manager hat WAYLAND_DISPLAY/
            #    DISPLAY der aktiven Session importiert.
            UNIT="terminal-browser-split-$$"
            if systemd-run --user --collect --unit="$UNIT" \
                 ghostty -e terminal-browser open "$URL" ''${FWD[@]+"''${FWD[@]}"} >/dev/null 2>&1; then
              sleep 2
              ST=$(systemctl --user is-active "$UNIT" 2>/dev/null || true)
              case "$ST" in
                active|activating)
                  echo "terminal-browser-split: kein laufendes Ghostty — Browser als neues Ghostty-Fenster auf der grafischen Session gestartet ($URL)"
                  exit 0
                  ;;
              esac
            fi
            die "kein laufendes Ghostty gefunden und Start auf der grafischen Session fehlgeschlagen — Split braucht ein offenes Ghostty-Fenster"
          fi

          # Unique Bus-Name des Ghostty-Prozesses.
          BUS=$(busctl --user list --no-legend 2>/dev/null | awk -v p="$GPID" '$2==p && !found {print $1; found=1}')
          [ -n "$BUS" ] || die "Ghostty-Prozess $GPID hat keine Session-Bus-Verbindung"
          mapfile -t WINS < <(gdbus introspect --session --dest "$BUS" --object-path /com/mitchellh/ghostty/window 2>/dev/null | awk '/node [0-9]+/{print $2}')
          NWINS=''${#WINS[@]}
          WIN=''${WINS[0]:-}
          [ -n "$WIN" ] || die "kein Fenster unter $BUS gefunden"
          if [ "$NWINS" -gt 1 ]; then echo "terminal-browser-split: $NWINS Fenster an $BUS — nehme window/$WIN" >&2; fi

          # Richtung: --split <dir> > Fenstergeometrie (window-calls) >
          # tty-Größe. TTY-Messung im Pane-Fall über das eigene pts, sonst
          # über ein Ghostty-Kind-pts (per SSH ist das eigene pts die
          # SSH-Verbindung, nicht das Fenster).
          DIR=right
          if [ -n "$FORCE_DIR" ]; then
            DIR=$FORCE_DIR
          else
            WID=$(gdbus call --session --dest org.gnome.Shell \
              --object-path /org/gnome/Shell/Extensions/Windows \
              --method org.gnome.Shell.Extensions.Windows.List 2>/dev/null | python3 -c "
          import sys, ast, json
          try:
            wins = json.loads(ast.literal_eval(sys.stdin.read().strip())[0])
            mine = [w for w in wins if 'ghostty' in str(w.get('wm_class')) and w.get('pid') == $GPID]
            if not mine:
              mine = [w for w in wins if 'ghostty' in str(w.get('wm_class')) and w.get('focus')]
            print(mine[0]['id'] if mine else 'none')
          except Exception:
            print('none')
          ")
            GEO=""
            if [ -n "$WID" ] && [ "$WID" != "none" ]; then
              GEO=$(gdbus call --session --dest org.gnome.Shell \
                --object-path /org/gnome/Shell/Extensions/Windows \
                --method org.gnome.Shell.Extensions.Windows.GetFrameRect "$WID" 2>/dev/null | python3 -c "
          import sys, ast, json
          try:
            d = json.loads(ast.literal_eval(sys.stdin.read().strip())[0])
            print(d['width'], d['height'])
          except Exception:
            print('none')
          ")
            fi
            if [ -n "$GEO" ] && [ "$GEO" != "none" ]; then
              # shellcheck disable=SC2086
              set -- $GEO
              if [ "$2" -gt "$1" ]; then DIR=down; fi
            else
              MEAS=""
              if [ "$SOURCE" = remote ]; then
                MEAS=$(ps -eo ppid=,tty= 2>/dev/null | awk -v g="$GPID" '$1==g && $2 ~ /^pts\// {print $2; exit}')
              fi
              [ -n "$MEAS" ] || MEAS=$MY_TTY
              read -r ROWS COLS < <(stty size < "/dev/$MEAS" 2>/dev/null) || true
              if [ "''${ROWS:-0}" -gt "''${COLS:-0}" ]; then DIR=down; fi
            fi
          fi

          # Split per GAction auslösen und die neu entstandene pts finden.
          BEFORE=$(find /dev/pts -maxdepth 1 -name '[0-9]*' -printf '%f\n' | sort -n | tr '\n' ' ')
          gdbus call --session --dest "$BUS" \
            --object-path "/com/mitchellh/ghostty/window/$WIN" \
            --method org.gtk.Actions.Activate "split-$DIR" '[]' '{}' >/dev/null \
            || die "split-$DIR fehlgeschlagen"
          sleep 1
          NEW=""
          for p in $(find /dev/pts -maxdepth 1 -name '[0-9]*' -printf '%f\n' | sort -n); do
            case " $BEFORE " in
              *" $p "*) ;;
              *) NEW=$p ;;
            esac
          done
          [ -n "$NEW" ] || die "keine neue pts entstanden — Split fehlgeschlagen"

          # Pane-Shell anhalten, damit ihr Prompt das Browser-Rendering
          # auf der geteilten pts nicht stört.
          PANEPID=$(ps -eo pid=,tty=,comm= 2>/dev/null | awk -v t="pts/$NEW" '$2==t && $3~/bash|zsh|fish|nu/ && !found {print $1; found=1}')
          if [ -n "$PANEPID" ]; then kill -STOP "$PANEPID"; fi

          # Browser headless an die neue pts binden (--ssh & Co. durchgereicht;
          # ohne DISPLAY/WAYLAND setzt das CLI selbst --ozone-platform=headless).
          PIXEL_TTY="/dev/pts/$NEW" setsid terminal-browser open "$URL" ''${FWD[@]+"''${FWD[@]}"} \
            </dev/pts/"$NEW" >/dev/pts/"$NEW" 2>/dev/null &
          # Browser-Key abwarten (Retry statt festes sleep — Start kann träge sein).
          KEY=none
          for _ in 1 2 3 4 5 6 7 8 9 10; do
            KEY=$(terminal-browser ls --all --json 2>/dev/null | python3 -c "
          import sys, json
          try:
            bs = json.load(sys.stdin)['browsers']
            mine = [b for b in bs if b['tty'] == '/dev/pts/$NEW']
            print(mine[0]['key'] if mine else 'none')
          except Exception:
            print('none')
          ")
            if [ "$KEY" != none ]; then break; fi
            sleep 1
          done
          if [ "$KEY" = none ]; then
            if [ -n "$PANEPID" ]; then kill -CONT "$PANEPID"; fi
            die "browser konnte nicht an pts/$NEW gestartet werden"
          fi

          # Pane-Shell automatisch fortsetzen, sobald der Browser weg ist.
          # shellcheck disable=SC2016
          KEY="$KEY" PANEPID="$PANEPID" setsid bash -c '
            while terminal-browser ls --all --json 2>/dev/null | grep -q "\"key\": \"$KEY\""; do
              sleep 2
            done
            kill -CONT "$PANEPID" 2>/dev/null
          ' </dev/null >/dev/null 2>&1 &

          echo "terminal-browser-split: Browser ($URL) im $DIR-Split-Pane (pts/$NEW, browser: $KEY, pane-shell pausiert: $PANEPID)"
        '';
      })
    ];

    # Skill-Links: generischer Ort (goose & co, wie im CLI-setup) plus die
    # optionalen Agent-Verzeichnisse mit ihrer jeweiligen Variante — jeweils
    # als gepatchte Kopie mit dem terminal-browser-split-Abschnitt.
    # window-calls-Extension als User-Symlink: wird von terminal-browser-split
    # für die adaptive Richtungs-Messung (Fenstergröße) und zum Auffinden des
    # fokussierten Ghostty-Fensters per SSH gebraucht.
    home.file = lib.mkMerge (
      [
        {
          # goose liest den generischen Ort ~/.agents/skills — bekommt als
          # einzige Kopie den goose-Ladehinweis in der description.
          ".agents/skills/terminal-browser".source = patchedSkill { variant = "default"; };

          ".local/share/gnome-shell/extensions/window-calls@domandoman.xyz".source =
            "${pkgs.gnomeExtensions.window-calls}/share/gnome-shell/extensions/window-calls@domandoman.xyz";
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
