# terminal-browser nach dem tmux-Substrat-Umbau: Der D-Bus/GAction-
# Workaround (terminal-browser-split, ~200 Zeilen) ist ENTFERNT — Ghostty
# startet jede Tab-Surface in tmux (modules/home/gui/ghostty.nix), das CLI
# erkennt $TMUX selbst und spaltet nativ über seinen tmux-Adapter. Was
# bleibt: das Paket, tb-open für TTY-freie Shells und die gepatchten
# Skill-Kopien.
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
    snapshot|click|fill|eval`. Im Web-Terminal kann der Browser zusätzlich
    in einem eigenen Tab starten: `POST /api/tabs {"name":"browser",
    "command":"terminal-browser open <url>"}` — das Kommando läuft erst,
    wenn der Tab geöffnet wird (Grafik-Frames erreichen nur Clients, die
    bereits attached sind).

    Nutzerpräferenz (verbindlich): Ohne explizite Anforderung in webterm den
    Browser als NEUER TAB öffnen — `curl -s 127.0.0.1:8765/api/tabs -d
    '{"name":"browser","command":"terminal-browser open <URL>"}'` (Tab
    erscheint in der Tab-Bar, Browser startet beim Öffnen des Tabs). In
    Ghostty als adaptiven Split (hohes Fenster → unten, sonst rechts):
    `[ "$(tmux display-message -p '#{window_height}')" -gt "$(tmux
    display-message -p '#{window_width}')" ] && D=down || D=right;
    terminal-browser open <URL> --split "$D"`. Kontext-Erkennung und
    Kurzrezepte: Skill `ai-terminal-shim`.

    In goose erscheint der Skill im System-Prompt mit Name + description-
    1-Zeiler; geladen wird er mit `load_skill(name: "terminal-browser")` —
    `load()` listet nur Recipes/Agents, KEINE Skills.
  '';

  # Kurzer Host-Anhang für die description — die Langversion (tmux-Substrat,
  # TTY-freie Shells, SSH) lebt im Skill-Body (skillNote).
  hostDescriptionLine = " IMPORTANT on this NixOS host: tmux is the terminal substrate everywhere (every Ghostty tab and /terminal) — user preference: in webterm open the browser as a NEW TAB, otherwise adaptive split right/down (recipes in the ai-terminal-shim skill); TTY-less shells use tb-open <url>.";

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
