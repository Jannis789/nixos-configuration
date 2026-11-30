# 0001 — Repo-Layout: hexagonal, aber nix-üblich

Status: **Accepted** (Etappen 1–4 umgesetzt, Branch `refactor/layout-e2-e4`)
Datum: 2026-11-30

## Kontext

Das Repo ist gewachsen: 89 Dateien, ein Host, ein Flake. Zwei Probleme:

1. **Ablage war historisch gewachsen** — Patches an drei Orten, ein Paket als
   Ordner *und* als Datei, Nix-Code in `assets/`, eine ungenutzte Rules-Datei
   auf der Wurzel.
2. **Keine Schichtung**: `modules/host/` (System) und `modules/*.nix`
   (Home-Manager) sagen *wo* etwas läuft, aber nicht *wofür* es da ist.
   Dadurch liegen CLI-Werkzeuge, GUI-Programme und Infrastruktur bunt
   nebeneinander.

## Entscheidung

Hexagonale Schichtung, soweit NixOS/Home-Manager das hergeben — kein
Sonderweg, sondern die übliche Community-Struktur (`hosts/`, `modules/nixos/`,
`modules/home/`, `packages/`, `overlays/`), nur konsequent zu Ende gedacht.

### Ports & Adapter, übersetzt

| Hexagonal | Hier | Inhalt | Regel |
|---|---|---|---|
| Domain / Policy | `hosts/<host>/` | *Was soll diese Maschine können?* Importe + Optionen, keine Implementierung | Darf nur Optionsnamen kennen, nie Pakete/Ports |
| Port | `modules/options/` + `hosts/<host>/` | Eigene Optionen (`programs.vscode-insiders`, `gooseAgent`, `programs.terminal-browser`) inkl. Typen und Defaults | Definiert, *dass* es etwas gibt — nicht *wie* |
| Driving Adapter (Eingabe) | `modules/home/cli/`, `modules/home/gui/`, `modules/nixos/web/` | Wie ich die Maschine bediene: Shell/TUI, Desktop, Browser | Importiert nie einen anderen Adapter |
| Driven Adapter (Ausgabe) | `modules/nixos/services/`, `modules/nixos/desktop/remote/` | Wie die Maschine mit der Außenwelt spricht: nginx, Authelia, ACME, agenix, Sunshine/Moonlight, rclone | idem |
| Shared Kernel | `packages/`, `assets/`, `secrets/`, `overlays/` | Builds, Daten, Keys, Overrides | Wird von Adaptern *benutzt*, benutzt selbst nichts |

### Zielstruktur

```
hosts/jannis/{configuration,hardware,home}.nix   # Policy
modules/options/                                 # Ports (Optionen)
modules/nixos/
  base/       boot network users nix-settings compatibility
  services/   nginx authelia acme-ddns agenix cockpit sonarqube
  desktop/    desktop editor gaming remote/{remote-desktop,sunshine,moonlight-web}
  web/        web-terminal
modules/home/
  cli/        atuin starship ssh goose heron terminal-browser rclone-kdbx
  gui/        gnome/{dock,extensions} theme font vscode-insiders
  common/     workspace solid-skills
  web/        vscode-serve-web
packages/<pkg>/…                                 # Builds
overlays/{default,vscode-insiders,remote-desktop,desktop,packages}.nix
assets/{patches/}                                 # alle .patch
assets/<feature>/…                               # nur Daten
secrets/{*.age, rules.nix, ssh-keys.nix}
.agents/                                         # Agent-Kontext (Repo-lokal)
```

Abweichungen vom ersten Entwurf, nach der Umsetzung korrigiert:

- **Patches → `assets/patches/`** statt `packages/patches/` (Vorgabe: ein Ort,
  und der gehört zu `assets/`).
- **`vscode-serve-web.nix` → `home/web/`** statt `nixos/web/`: der Dienst ist ein
  **systemd-User-Service** von Home-Manager und liest `programs.vscode-insiders`
  aus dem User-Namespace. Als NixOS-Modul existiert die Option dort nicht
  (Eval-Fehler). `web/` bleibt die Achse „im Browser ausgeliefert".
- **`sunshine`/`moonlight` → `desktop/remote/`** statt `nixos/remote/`: sie sind
  Teil der Desktop-Fähigkeit, nicht ein eigener Bereich.
- **Eigene Pakete unter `pkgs.local.<name>`** statt flach in `pkgs`: `overlays/local.nix`
  bündelt alle sechs Pakete aus `packages/`, Module/Hosts kennen keine Pfade mehr.
  Flache Namen (`pkgs.helium`) hätten den globalen Namensraum mit Namen belegt,
  die es in nixpkgs nicht gibt; ein späteres Upstream-Paket desselben Namens würde
  dann stillschweigend überschrieben.
- **`selkies` entfernt** (2026-11-30): Modul, Paket und Overlay gelöscht —
  konnte keine adaptive Auflösung und blieb hinter Sunshine zurück.
- **Overlays nach Gruppe**, nicht nach Paket: `vscode-insiders`, `remote-desktop`,
  `desktop`, `packages` — `default.nix` faltet sie mit `foldl'`.

### Grenzfälle, bewusst entschieden

- **`terminal-browser`** startet ein Ghostty-Fenster, ist aber ein
  CLI-Werkzeug (Einstieg + Steuerung über Kommandos) → `home/cli/`.
- **`vscode-insiders`** ist beides: GUI-App (`home/gui/`) und Web-Server
  (`nixos/web/`). Die Option bleibt in `modules/options/`, die zwei Adapter
  lesen sie.
- **`web-terminal` / `serve-web`** sind „GUI im Browser", hängen aber an
  nginx + systemd → `nixos/web/`, nicht `home/gui/`.
- **`rclone-kdbx`** ist ein Sync-Service ohne UI → `home/cli/` (läuft als
  User-Service, kein Systemdienst).
- **`assets/`** enthält *nur Daten* (HTML/JS/CSS/MD/JSON), die per Pfad
  gerendert werden. Kein Nix-Code, keine Patches, keine Skripte mit Logik.

## Migration (jede Etappe einzeln baubar)

| Etappe | Inhalt | Gate |
|---|---|---|
| **E1** ✅ | Patches an einen Ort, Paketordner vereinheitlicht, Hub raus, `secrets/rules.nix` + `secrets/ssh-keys.nix` | `nix eval …drvPath` |
| **E2** ✅ | `overlays.nix` → `overlays/{default,vscode-insiders,remote-desktop,desktop,packages}.nix` | idem |
| **E3** ✅ | `modules/host/` → `modules/nixos/{base,services,desktop,web}`; `default.nix` wird Aggregator | idem + `switch` |
| **E4** ✅ | `modules/*.nix` → `modules/home/{cli,gui,common,web}`; Options-Teile nach `modules/options/` | idem + `switch` |

Regel für jede Etappe: **nur Pfade und Importe**, kein Verhaltenswechsel.
Danach `nix fmt` und ein `switch`, dann erst die nächste Etappe.

## Konsequenzen

- `hosts/*` bleibt lesbar als „Fähigkeitsliste" des Hosts.
- Neue Features haben genau einen richtigen Platz; die Frage „wohin?"
  beantwortet die Tabelle in `README.md`.
- Preis: eine Import-Ebene mehr und Dateien, die umziehen. Deshalb in
  Etappen, nicht in einem Rutsch.
