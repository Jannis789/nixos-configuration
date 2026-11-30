# nixos-configuration — Layout & Konventionen

NixOS + Home-Manager für Host `jannis`, ein Flake.
Diese Datei sagt **wo was hingehört**. Für Agenten: [`AGENTS.md`](AGENTS.md)
(Einstieg, Kommandos, WIP). Secrets: [`secrets/README.md`](secrets/README.md).
Architektur-Entscheidungen: [`.agents/decisions/`](.agents/decisions/).

## Schnellstart

```bash
sudo nixos-rebuild switch --flake .#jannis   # deployen (vorher `git add -A`!)
nix fmt                                     # nixfmt-tree, identisch zur CI
nix eval --raw .#nixosConfigurations.jannis.config.system.build.toplevel.drvPath
```

CI: `build.yml` (Eval + `nix build --dry-run`, kein voller Build — agenix
entschlüsselt nur auf dem Host) und `nixfmt.yml` (formatiert und committet).

## Baum

```
.
├── .agents                     # Agent-Kontext für dieses Repo
│   ├── decisions/              #   ADRs (0001 = dieses Layout)
│   └── README.md
├── assets                      # NUR Daten: HTML/JS/CSS/MD/JSON, kein Nix-Code
│   ├── goose                   #   Globaler Kontext + Provider-Templates
│   │   ├── skills/*.md         #     ein Skill pro Datei, alphabetisch in den Index
│   │   ├── custom_*.json       #     __GOOSE_VERSION__ wird von modules/goose.nix gefüllt
│   │   └── goose.md
│   └── web-terminal            #   Web-Terminal (server.mjs, index.html, vendor/)
│       └── vendor/             #     gepinnte Fremd-Artefakte (webterm, xterm.css)
├── .github/workflows           # build.yml (eval+dry-run), nixfmt.yml (Auto-Format)
├── hosts
│   └── jannis
│       ├── configuration.nix   #   Policy: welche Fähigkeiten hat dieser Host
│       ├── hardware-configuration.nix  #   GENERIERT — nicht editieren
│       └── home.nix            #   Policy: welche User-Fähigkeiten
├── modules
│   ├── host/                   # NixOS-Module (system.*), Aggregator: default.nix
│   │   ├── default.nix         #   einzige Import-Liste der system-Module
│   │   ├── boot.nix  network.nix  users.nix  nix-settings.nix  compatibility.nix
│   │   ├── nginx.nix  authelia.nix  acme-ddns.nix  agenix.nix  cockpit.nix  sonarqube.nix
│   │   ├── desktop.nix  editor.nix  gaming.nix
│   │   ├── remote-desktop.nix  sunshine.nix  moonlight-web.nix  selkies.nix (deaktiviert)
│   │   └── web-terminal.nix
│   ├── gnome/                  # Modulgruppe: default.nix + dock.nix + extensions.nix
│   └── *.nix                   # Home-Manager-Module (theme, ssh, vscode-insiders, …)
├── packages                    # Builds (callPackage-Ziele)
│   ├── patches/                #   ALLE .patch-Dateien
│   ├── sunshine-display-mode/  #   Ordner-Form: default.nix + Quelle
│   ├── kdbx-keychain-keyfile-host/  #   Ordner-Form: default.nix + host.py
│   └── hanabi.nix  helium.nix  moonlight-web.nix  selkies.nix  terminal-browser.nix
├── secrets                     # alles mit Keys
│   ├── README.md               #   Workflow: Secret anlegen, nutzen, rotieren
│   ├── rules.nix               #   Empfänger-Regeln (ops-Datei, nicht importiert)
│   ├── ssh-keys.nix            #   öffentliche SSH-Keys (flake.nix importiert sie)
│   └── *.age
├── overlays.nix                # Overlays (sunshine-virtual, grd-vnc, helium, …)
├── AGENTS.md  README.md  flake.nix  flake.lock  treefmt.toml  .gitignore
```

## Wohin gehört was

| Ordner | Inhalt | Entscheidungsregel |
|---|---|---|
| Wurzel | `flake.nix`, `flake.lock`, `treefmt.toml`, `README.md`, `AGENTS.md`, `.gitignore` | Nur Build-/Meta-Dateien. Kein Code, keine Patches, keine Daten. |
| `hosts/<host>/` | `configuration.nix`, `hardware-configuration.nix`, `home.nix` | Policy: *was* die Maschine können soll (Importe + Optionen), keine Implementierung. Ein Ordner pro Host. |
| `modules/host/` | NixOS-Module mit `system.*`-Optionen | Import über `modules/host/default.nix`; neue Datei dort eintragen. |
| `modules/*.nix` | Home-Manager-Module (`home.*`, `programs.*`) | Import über `hosts/<host>/home.nix`; neue Datei dort eintragen. |
| `modules/<gruppe>/` | Modul + eng zugehörige Teile | Sobald ein Modul mehr als eine Datei braucht (`gnome/`). |
| `packages/` | `callPackage`-Ziele | Eine Datei → `packages/<name>.nix`. Mehrere Dateien → `packages/<name>/default.nix` **plus** Geschwisterdateien, kein Namensvetter `<name>.nix` daneben. |
| `packages/patches/` | **Alle** `.patch` | Patches sind Build-Inputs — nicht `assets/`, nicht Wurzel. |
| `assets/` | HTML/JS/CSS, Markdown, JSON-Templates, Bilder | Wird per Pfad (`../../assets/…`) gerendert oder ausgeliefert. **Kein Nix-Code, keine Patches, keine Secrets.** Unterordner pro Feature, Fremd-Artefakte unter `vendor/`. |
| `secrets/` | `*.age`, Regeln, öffentliche Keys | Alles rund um Keys/Verschlüsselung. Details: `secrets/README.md`. |
| `.agents/` | ADRs, repo-lokale Skills | Was nur für dieses Repo gilt. Globale Skills liegen in `~/.agents/skills` (home-manager). |
| `.github/workflows/` | CI | — |

Kurzform für „wohin damit?":

1. Wird es **gebaut** (Derivation)? → `packages/`
2. Ist es ein **Patch**? → `packages/patches/`
3. **Konfiguriert** es das System? → `modules/host/`
4. **Konfiguriert** es den User? → `modules/`
5. Wird es **ausgeliefert/gerendert** (HTML, MD, Template)? → `assets/`
6. Hat es mit **Keys/Verschlüsselung** zu tun? → `secrets/`

## Zielbild (in Arbeit)

Hexagonale Schichtung, nix-üblich umgesetzt: `hosts/` = Policy,
`modules/options/` = Ports, `modules/nixos/*` + `modules/home/{cli,gui}` =
Adapter, `packages/ assets/ secrets/ overlays/` = geteilter Kern.
Begründung, Grenzfälle und Migrationsplan:
[`.agents/decisions/0001-repo-layout.md`](.agents/decisions/0001-repo-layout.md).

| Etappe | Inhalt | Status |
|---|---|---|
| E1 | Patches an einen Ort, Paketordner vereinheitlicht, Hub raus, `secrets/rules.nix` + `secrets/ssh-keys.nix` | ✅ |
| E2 | `overlays.nix` → `overlays/{default,sunshine,helium}.nix` | offen |
| E3 | `modules/host/` → `modules/nixos/{base,services,desktop,web}` | offen |
| E4 | `modules/*.nix` → `modules/home/{cli,gui,common}`, Optionen → `modules/options/` | offen |

## Regeln

- `hosts/*/hardware-configuration.nix` wird generiert (`nixos-generate-config`) — nicht editieren.
- **Keine Klartext-Secrets** im Repo und **nichts per Interpolation in den Nix-Store** — Keys zur Laufzeit aus `/run/agenix/…`.
- Neue `.age`-Datei ⇒ Rule in `secrets/rules.nix` ergänzen **und** in `modules/host/agenix.nix` deklarieren.
- Neue Dateien müssen **gestaged** sein (`git add`), sonst sieht `nixos-rebuild` sie nicht.
- Dateinamen in `kebab-case`; ein Modul pro Feature, Name = Feature.
- Keine Build-Artefakte committen (`result`, `__pycache__`, `out/`, `*.vsix`).
- Fremdcode nur unter `assets/<feature>/vendor/`, mit Herkunft und Version im dortigen README.
