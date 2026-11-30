# nixos-configuration — Layout & Konventionen

NixOS + Home-Manager für Host `jannis`, ein Flake, ein Host.
Diese Datei sagt **wo was hingehört** — nicht wie die Module funktionieren
(das steht in den Modulen selbst) und nicht, wie Secrets funktionieren
(das steht in [`secrets/README.md`](secrets/README.md)).

## Schnellstart

```bash
sudo nixos-rebuild switch --flake .#jannis   # deployen
nix fmt                                     # nixfmt-tree (identisch zur CI)
nix eval --raw .#nixosConfigurations.jannis.config.system.build.toplevel.drvPath  # was die CI macht
```

CI: `build.yml` (Eval + `nix build --dry-run`, kein voller Build — agenix
entschlüsselt nur auf dem Host) und `nixfmt.yml` (formatiert und committet).

## Baum (89 Dateien, Stand `7ae477f`)

```
.
├── assets                      # Daten, die ins System gerendert werden (kein Nix-Code)
│   ├── goose                   # goose: globaler Kontext + Provider-Templates
│   │   ├── skills/*.md         #   ein Skill pro Datei, wird in den Index sortiert
│   │   ├── custom_*.json       #   __GOOSE_VERSION__-Platzhalter, von modules/goose.nix gefüllt
│   │   └── goose.md
│   ├── hub/index.html          # Dashboard, von nginx.nix als root ausgeliefert
│   ├── web-terminal            # Web-Terminal (server.mjs + index.html + vendor/)
│   │   └── vendor/             #   gepinnte Fremd-Artefakte (webterm, xterm.css)
│   └── ssh-keys.nix            # ← Nix-Daten in assets/ (siehe Abweichungen)
├── .github/workflows           # build.yml (eval+dry-run), nixfmt.yml (Auto-Format)
├── hosts
│   └── jannis
│       ├── configuration.nix   #   system-seitig, importiert modules/host
│       ├── hardware-configuration.nix  #   GENERIERT — nicht von Hand editieren
│       └── home.nix            #   user-seitig, importiert modules/*.nix
├── modules
│   ├── host/                   # NixOS-Module (system.*), gesammelt via default.nix
│   │   ├── default.nix         #   einzige Import-Liste für system-Module
│   │   ├── agenix.nix  authelia.nix  nginx.nix  web-terminal.nix  …
│   │   ├── sunshine.nix  remote-desktop.nix  moonlight-web.nix  gaming.nix
│   │   └── selkies.nix         #   derzeit deaktiviert (siehe default.nix)
│   ├── gnome/                  # Modulgruppe: default.nix + dock.nix + extensions.nix
│   └── *.nix                   # Home-Manager-Module (theme, ssh, vscode-insiders, …)
├── packages                    # Package-Definitionen (callPackage-Ziele)
│   ├── patches/                #   ALLE .patch-Dateien
│   ├── kdbx-keychain-keyfile-host/   # Paket mit eigenem Quellfile (host.py)
│   ├── kdbx-keychain-keyfile-host.nix
│   ├── sunshine-display-mode.nix
│   ├── sunshine-display-mode.py      # ← Quelle liegt neben der .nix (siehe Abweichungen)
│   ├── libvncserver-prefer-tight.patch  # ← Patch neben den .nix (siehe Abweichungen)
│   └── hanabi.nix  helium.nix  moonlight-web.nix  selkies.nix  terminal-browser.nix
├── secrets                     # agenix: .age-Dateien + öffentliches Key-Material
│   ├── README.md               #   Workflow: neues Secret anlegen, rotieren, nutzen
│   └── *.age
├── agenix-rules.nix            # ← Nix-Code auf der Wurzel (siehe Abweichungen)
├── overlays.nix                # alle Overlays (sunshine-virtual, grd-vnc, helium, …)
├── flake.nix  flake.lock
├── treefmt.toml
└── .gitignore
```

## Wohin gehört was

| Ordner | Inhalt | Entscheidungsregel |
|---|---|---|
| Wurzel | `flake.nix`, `flake.lock`, `treefmt.toml`, `README.md`, `.gitignore` | Nur Build-/Meta-Dateien. Kein Code, keine Patches, keine Daten. |
| `hosts/<host>/` | `configuration.nix`, `hardware-configuration.nix`, `home.nix` | Alles, was nur diese Maschine betrifft. Ein Ordner pro Host. |
| `modules/host/` | NixOS-Module mit `system.*`-Optionen | Wird über `modules/host/default.nix` importiert; neue Datei dort eintragen. |
| `modules/*.nix` | Home-Manager-Module (`home.*`, `programs.*`) | Wird über `hosts/<host>/home.nix` importiert; neue Datei dort eintragen. |
| `modules/<gruppe>/` | Modul + eng zugehörige Teile | Sobald ein Modul mehr als eine Datei braucht (`gnome/`). |
| `packages/` | `callPackage`-Ziele | Eine Datei → `packages/<name>.nix`. Mehrere Dateien → `packages/<name>/default.nix` **plus** Geschwisterdateien, kein Namensvetter `<name>.nix` daneben. |
| `packages/patches/` | **Alle** `.patch` | Patches sind Build-Inputs von Paketen/Overlays — nicht `assets/`, nicht Wurzel. |
| `assets/` | HTML/JS/CSS, Markdown-Skills, JSON-Templates, Bilder | Wird per Pfad (`../../assets/…`) ins System gerendert oder ausgeliefert. **Kein ausführbarer Nix-Code, keine Secrets.** Unterordner pro Feature, Fremd-Artefakte unter `vendor/`. |
| `secrets/` | `*.age`, Regeln, öffentliche Keys | Alles, was mit Verschlüsselung/Keys zu tun hat. Details: `secrets/README.md`. |
| `.github/workflows/` | CI | — |

Kurzform für die Frage „wohin damit?“:

1. Wird es **gebaut** (Derivation)? → `packages/`
2. Ist es ein **Patch**? → `packages/patches/`
3. **Konfiguriert** es das System? → `modules/host/`
4. **Konfiguriert** es den User? → `modules/`
5. Wird es **ausgeliefert/gerendert** (HTML, MD, Template)? → `assets/`
6. Hat es mit **Keys/Verschlüsselung** zu tun? → `secrets/`

## Bekannte Abweichungen (Aufräumliste)

| Ist | Soll | Warum | Referenz |
|---|---|---|---|
| `packages/libvncserver-prefer-tight.patch` | `packages/patches/libvncserver-prefer-tight.patch` | Einziger Patch neben den `.nix`; die anderen zwei liegen in `patches/` | `overlays.nix:187` |
| `packages/sunshine-display-mode.py` (21 KB) | `packages/sunshine-display-mode/{default.nix,sunshine-display-mode.py}` | Quelltext neben Paketdefinition; Ordner-Form ist bei `kdbx-keychain-keyfile-host` schon etabliert | `modules/host/sunshine.nix:46` |
| `packages/kdbx-keychain-keyfile-host/` **und** `…-host.nix` | `packages/kdbx-keychain-keyfile-host/{default.nix,host.py}` | Zwei Namensvettern (Ordner + Datei) für ein Paket; eine Form wählen | `hosts/jannis/home.nix:19` |
| `agenix-rules.nix` (Wurzel) | `secrets/rules.nix` **oder** in `modules/host/agenix.nix` importieren | Nix-Code auf der Wurzel; wird derzeit von **nichts** importiert (nur in `secrets/README.md` erwähnt) und ist unvollständig: `secrets/nixos-secrets-token.age` fehlt | — |
| `assets/ssh-keys.nix` | `secrets/ssh-keys.nix` | Nix-Code in `assets/`; inhaltlich Key-Material | `flake.nix:64` |
| `overlays.nix` (12,8 KB, 248 Zeilen) | optional `overlays/{default,sunshine,helium}.nix` | Wurzel-Hygiene; pro Overlay eine Datei, `default.nix` importiert | `flake.nix:66` |
| `packages/__pycache__/` (auf Platte) | löschen | Python-Bytecode aus Ad-hoc-Test; ist gitignored, liegt aber noch im Tree | — |

Alle Moves sind reine Pfadänderungen (Referenzen in der Tabelle) — keine
Verhaltensänderung. Reihenfolge, wenn aufgeräumt wird: erst `packages/patches/`,
dann die beiden Paket-Ordner, dann `secrets/`.

## Regeln

- `hosts/*/hardware-configuration.nix` ist generiert (`nixos-generate-config`) — nicht editieren.
- **Keine Klartext-Secrets im Repo und nicht in den Nix-Store interpolieren** — Keys zur Laufzeit aus `/run/agenix/…` lesen (Details: `secrets/README.md`).
- Neue `.age`-Datei ⇒ Rule ergänzen **und** in `modules/host/agenix.nix` deklarieren.
- Neue Dateien im Flake müssen **gestaged** sein (`git add`), sonst sieht `nixos-rebuild` sie nicht.
- Dateinamen in `kebab-case`; ein Modul pro Feature, Name = Feature.
- Keine Build-Artefakte committen (`result`, `__pycache__`, `.vsix`, `out/`).
- Fremdcode nur unter `assets/<feature>/vendor/` und mit Herkunft/Version im README dort.
