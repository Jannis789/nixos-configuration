# 0001 — Repo-Layout: hexagonal, aber nix-üblich

Status: **Accepted** (Etappe 1 umgesetzt, Etappen 2–4 offen)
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
| Driven Adapter (Ausgabe) | `modules/nixos/services/`, `modules/nixos/remote/` | Wie die Maschine mit der Außenwelt spricht: nginx, Authelia, ACME, agenix, Sunshine/Moonlight, rclone | idem |
| Shared Kernel | `packages/`, `assets/`, `secrets/`, `overlays/` | Builds, Daten, Keys, Overrides | Wird von Adaptern *benutzt*, benutzt selbst nichts |

### Zielstruktur

```
hosts/jannis/{configuration,hardware,home}.nix   # Policy
modules/options/                                 # Ports (Optionen)
modules/nixos/
  base/       boot network users nix-settings compatibility
  services/   nginx authelia acme-ddns agenix cockpit sonarqube
  desktop/    gnome(host) gaming remote-desktop/{sunshine,moonlight,selkies}
  web/        web-terminal vscode-serve-web
modules/home/
  cli/        atuin starship ssh goose heron terminal-browser rclone-kdbx
  gui/        gnome/{dock,extensions} theme font vscode-insiders
  common/     workspace solid-skills
packages/{patches/, <pkg>/…}                     # Builds
overlays/{default,sunshine,helium}.nix
assets/<feature>/…                               # nur Daten
secrets/{*.age, rules.nix, ssh-keys.nix}
.agents/                                         # Agent-Kontext (Repo-lokal)
```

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
| **E2** | `overlays.nix` → `overlays/{default,sunshine,helium}.nix` | idem |
| **E3** | `modules/host/` → `modules/nixos/{base,services,desktop,web}`; `default.nix` wird Aggregator | idem + `switch` |
| **E4** | `modules/*.nix` → `modules/home/{cli,gui,common}`; Options-Teile nach `modules/options/` | idem + `switch` |

Regel für jede Etappe: **nur Pfade und Importe**, kein Verhaltenswechsel.
Danach `nix fmt` und ein `switch`, dann erst die nächste Etappe.

## Konsequenzen

- `hosts/*` bleibt lesbar als „Fähigkeitsliste" des Hosts.
- Neue Features haben genau einen richtigen Platz; die Frage „wohin?"
  beantwortet die Tabelle in `README.md`.
- Preis: eine Import-Ebene mehr und Dateien, die umziehen. Deshalb in
  Etappen, nicht in einem Rutsch.
