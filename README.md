# nixos-configuration — Layout & Konventionen

NixOS + Home-Manager für Host `jannis`, ein Flake.
Diese Datei sagt **wo was hingehört**. Für Agenten: [`AGENTS.md`](AGENTS.md)
(Einstieg, Kommandos, WIP). Secrets: [`secrets/README.md`](secrets/README.md).
Architektur-Entscheidungen: [`.agents/decisions/`](.agents/decisions/).

## Schnellstart

```bash
git add -A                                  # PFLICHT: ungetrackte Dateien sieht das Flake nicht
sudo nixos-rebuild switch --flake .#jannis   # deployen
nix fmt                                     # nixfmt-tree, identisch zur CI
nix eval --raw .#nixosConfigurations.jannis.config.system.build.toplevel.drvPath
```

CI: `build.yml` (Eval + `nix build --dry-run`, kein voller Build — agenix
entschlüsselt nur auf dem Host) und `nixfmt.yml` (formatiert und committet).

## Baum

```
.
├── .agents
│   ├── decisions
│   │   └── 0001-repo-layout.md
│   └── README.md
├── .github
│   └── workflows
│       ├── build.yml
│       └── nixfmt.yml
├── assets
│   ├── goose
│   │   ├── skills
│   │   │   ├── goose-doc-guide.md
│   │   │   ├── solid.md
│   │   │   ├── terminal-browser.md
│   │   │   └── web-search.md
│   │   ├── custom_nous.json
│   │   ├── custom_opencode.json
│   │   ├── custom_zai.json
│   │   └── goose.md
│   ├── patches
│   │   ├── libvncserver-prefer-tight.patch
│   │   ├── sunshine-mutter-input.patch
│   │   └── xdg-desktop-portal-gnome-virtual-monitor-size.patch
│   └── web-terminal
│       ├── vendor
│       │   ├── webterm
│       │   │   ├── README.md
│       │   │   ├── webterm.css
│       │   │   └── webterm.standalone.global.js
│       │   └── xterm.css
│       ├── index.html
│       └── server.mjs
├── hosts
│   └── jannis
│       ├── configuration.nix
│       ├── hardware-configuration.nix
│       └── home.nix
├── modules
│   ├── options
│   │   ├── home.nix
│   │   ├── hub.nix
│   │   ├── nixos.nix
│   │   └── vscode-insiders.nix
│   ├── nixos
│   │   ├── base
│   │   │   ├── boot.nix
│   │   │   ├── compatibility.nix
│   │   │   ├── default.nix
│   │   │   ├── network.nix
│   │   │   ├── nix-settings.nix
│   │   │   └── users.nix
│   │   ├── desktop
│   │   │   ├── remote
│   │   │   │   ├── default.nix
│   │   │   │   ├── moonlight-web.nix
│   │   │   │   ├── remote-desktop.nix
│   │   │   │   └── sunshine.nix
│   │   │   ├── default.nix
│   │   │   ├── desktop.nix
│   │   │   ├── editor.nix
│   │   │   └── gaming.nix
│   │   ├── services
│   │   │   ├── acme-ddns.nix
│   │   │   ├── agenix.nix
│   │   │   ├── authelia.nix
│   │   │   ├── cockpit.nix
│   │   │   ├── default.nix
│   │   │   ├── nginx.nix
│   │   │   └── sonarqube.nix
│   │   ├── web
│   │   │   ├── default.nix
│   │   │   └── web-terminal.nix
│   │   └── default.nix
│   └── home
│       ├── cli
│       │   ├── atuin.nix
│       │   ├── default.nix
│       │   ├── goose.nix
│       │   ├── heron.nix
│       │   ├── rclone-kdbx.nix
│       │   ├── ssh.nix
│       │   ├── starship.nix
│       │   └── terminal-browser.nix
│       ├── common
│       │   ├── default.nix
│       │   ├── solid-skills.nix
│       │   └── workspace.nix
│       ├── gui
│       │   ├── gnome
│       │   │   ├── default.nix
│       │   │   ├── dock.nix
│       │   │   └── extensions.nix
│       │   ├── default.nix
│       │   ├── font.nix
│       │   ├── theme.nix
│       │   └── vscode-insiders.nix
│       ├── web
│       │   ├── default.nix
│       │   └── vscode-serve-web.nix
│       └── default.nix
├── overlays
│   ├── default.nix
│   ├── desktop.nix
│   ├── local.nix
│   ├── remote-desktop.nix
│   └── vscode-insiders.nix
├── packages
│   ├── kdbx-keychain-keyfile-host
│   │   ├── default.nix
│   │   └── host.py
│   ├── sunshine-display-mode
│   │   ├── default.nix
│   │   └── sunshine-display-mode.py
│   ├── hanabi.nix
│   ├── helium.nix
│   ├── moonlight-web.nix
│   └── terminal-browser.nix
├── secrets
│   ├── README.md
│   ├── rules.nix
│   ├── ssh-keys.nix
│   └── *.age
├── .gitignore
├── AGENTS.md
├── README.md
├── flake.lock
├── flake.nix
└── treefmt.toml
```

## Wohin gehört was

| Ordner | Inhalt | Entscheidungsregel |
|---|---|---|
| Wurzel | `flake.nix`, `flake.lock`, `treefmt.toml`, `README.md`, `AGENTS.md`, `.gitignore` | Nur Build-/Meta-Dateien. Kein Code, keine Patches, keine Daten. |
| `hosts/<host>/` | `configuration.nix`, `hardware-configuration.nix`, `home.nix` | Policy: *was* die Maschine können soll (Importe + Optionen), keine Implementierung. Ein Ordner pro Host. |
| `modules/options/` | `options.*`-Deklarationen (Typ, Default, Beschreibung) | Nur Ports: kein `systemd`, kein `programs`, kein `home.file`. Zwei Einstiegspunkte: `home.nix` (Home-Manager-Namespace, importiert von `hosts/<host>/home.nix`) und `nixos.nix` (NixOS-Namespace, importiert von `hosts/<host>/configuration.nix`). Eine Option gehört in genau einen davon — sonst kennt der andere Namespace sie nicht. |
| `modules/nixos/<bereich>/` | NixOS-Module mit `system.*` | Bereich: `base`, `services`, `desktop`, `web`. Neue Datei im `default.nix` des Bereichs eintragen. |
| `modules/nixos/desktop/remote/` | Remote-Desktop-Adapter | sunshine, moonlight-web, remote-desktop — alles, was einen entfernten Bildschirm liefert. |
| `modules/home/cli/` | Home-Manager-Module ohne Display | Shell, TUI, Agenten, Sync-Dienste (atuin, starship, ssh, goose, heron, rclone-kdbx). |
| `modules/home/gui/` | Home-Manager-Module mit Display/GNOME/D-Bus | Theme, Fonts, GNOME-Extensions, VS-Code-Desktop. |
| `modules/home/common/` | Home-Manager ohne UI-Bezug | `workspace.nix`, `solid-skills.nix`. |
| `modules/home/web/` | Browser-ausgelieferte User-Services | `vscode-serve-web.nix`. Liegt unter `home`, weil der Service `config.programs.vscode-insiders` (User-Option) liest. |
| `modules/<bereich>/<feature>/` | Modul + eng zugehörige Teile | Sobald ein Feature mehr als eine Datei braucht (`gui/gnome/`). |
| `overlays/` | Ein Overlay pro Gruppe, `default.nix` = Aggregator | Neue Overlay-Gruppe in `overlays/default.nix` zur `groups`-Liste. **Eigene Pakete** aus `packages/` erscheinen ausschließlich über `overlays/local.nix` als `pkgs.local.<name>` — Module und Hosts referenzieren `packages/` nie per Pfad (kein `../../packages/…`). |
| `packages/` | `callPackage`-Ziele | Eine Datei → `packages/<name>.nix`. Mehrere Dateien → `packages/<name>/default.nix` **plus** Geschwisterdateien, kein Namensvetter `<name>.nix` daneben. |
| `assets/patches/` | **Alle** `.patch` | Ein Ort für alle Patches, egal zu welchem Paket. Kein `packages/patches/`. |
| `assets/<feature>/` | HTML/JS/CSS, Markdown, JSON-Templates, Bilder | Wird per Pfad (`../../assets/…`) gerendert oder ausgeliefert. **Kein Nix-Code, keine Secrets.** Fremd-Artefakte unter `vendor/`. |
| `secrets/` | `*.age`, Regeln, öffentliche Keys | Alles rund um Keys/Verschlüsselung. Details: `secrets/README.md`. |
| `.agents/` | ADRs, repo-lokale Skills | Was nur für dieses Repo gilt. Globale Skills liegen in `~/.agents/skills` (home-manager). |
| `.github/workflows/` | CI | — |

Kurzform für „wohin damit?":

1. Ist es eine **Option** (Typ/Default), die mehrere Adapter lesen? → `modules/options/`
2. **Konfiguriert** es das System? → `modules/nixos/<bereich>/`
3. **Konfiguriert** es den User? → `modules/home/{cli,gui,common,web}/`
4. Wird es **gebaut** (Derivation)? → `packages/`
5. Ist es ein **Patch**? → `assets/patches/`
6. Wird es **ausgeliefert/gerendert** (HTML, MD, Template)? → `assets/`
7. Hat es mit **Keys/Verschlüsselung** zu tun? → `secrets/`

## Architektur

Hexagonale Schichtung, nix-üblich umgesetzt:

| Schicht | Ort | Rolle |
|---|---|---|
| Domain / Policy | `hosts/` | Entscheidet, *was* aktiv ist |
| Ports | `modules/options/` | Optionen als Vertrag (Typen, Defaults) |
| Treibende Adapter | `modules/home/*`, `modules/nixos/{web,desktop}` | Setzen Policy in Verhalten um |
| Getriebene Adapter | `modules/nixos/{services,desktop/remote}` | Sprechen mit Außenwelt (Ports, Dienste, Patches) |
| Shared Kernel | `packages/`, `overlays/`, `assets/`, `secrets/` | Wird von mehreren Adaptern benutzt |

Regel: Adapter kennen einander nicht. Zwei Adapter, die dasselbe Verhalten
brauchen (Desktop-VS-Code und Web-VS-Code), teilen es über eine Option —
nicht durch Import des jeweils anderen Moduls.

Begründung, Grenzfälle und Historie:
[`.agents/decisions/0001-repo-layout.md`](.agents/decisions/0001-repo-layout.md).

## Regeln

- `hosts/*/hardware-configuration.nix` wird generiert (`nixos-generate-config`) — nicht editieren.
- **Keine Klartext-Secrets** im Repo und **nichts per Interpolation in den Nix-Store** — Keys zur Laufzeit aus `/run/agenix/…`.
- Neue `.age`-Datei ⇒ Rule in `secrets/rules.nix` ergänzen **und** in `modules/nixos/services/agenix.nix` deklarieren.
- Neue Dateien müssen **gestaged** sein (`git add`), sonst sieht `nixos-rebuild` sie nicht.
- Dateinamen in `kebab-case`; ein Modul pro Feature, Name = Feature.
- Keine Build-Artefakte committen (`result`, `__pycache__`, `out/`, `*.vsix`).
- Fremdcode nur unter `assets/<feature>/vendor/`, mit Herkunft und Version im dortigen README.
