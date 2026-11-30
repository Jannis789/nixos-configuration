# AGENTS.md

Einstieg für Agenten (goose, Claude, Copilot, …) in dieses Repo.
**Layout & Konventionen:** [`README.md`](README.md) · **Secrets:** [`secrets/README.md`](secrets/README.md) · **Entscheidungen:** [`.agents/decisions/`](.agents/decisions/)

## Was das ist

NixOS + Home-Manager für **einen** Host (`jannis`), ein Flake. Kein Multi-Host,
kein Server-Cluster. Änderungen landen über `nixos-rebuild switch` auf der
laufenden Maschine — es gibt keine Staging-Umgebung, also: erst evaluieren,
dann schalten.

## Kommandos

```bash
nix eval --raw .#nixosConfigurations.jannis.config.system.build.toplevel.drvPath   # was die CI macht
sudo nixos-rebuild switch --flake .#jannis                                        # deployen
nix fmt                                                                           # nixfmt-tree
git add -A   # PFLICHT vor switch: ungetrackte Dateien sieht das Flake nicht
```

CI (`.github/workflows/`): `build.yml` = Eval + `nix build --dry-run`
(kein voller Build — agenix entschlüsselt nur auf dem Host), `nixfmt.yml`
formatiert und committet selbst.

## Arbeitsweise

- Branch von `v2`, PR gegen `v2`, **Squash-Merge** (Historie bleibt linear).
- Eine Etappe pro PR, Gate = Eval (und bei Verhaltensänderung ein Switch).
- Nur Pfade/Importe verschieben und Verhalten ändern nie im selben Commit.
- Neue Dateien müssen gestaged sein, sonst sind sie für das Flake unsichtbar.
- `nix eval` statt „wird schon": Pfadfehler fallen erst beim Eval auf.

## Harte Regeln

1. **Keine Klartext-Secrets** im Repo und **nichts per Interpolation in den
   Nix-Store** (`.drv`, Build-Logs und Store-Pfade sind world-readable).
   Keys zur Laufzeit aus `/run/agenix/…` lesen.
2. `hosts/*/hardware-configuration.nix` ist generiert — nicht editieren.
3. Patches ausschließlich in `packages/patches/`.
4. `assets/` = Daten (HTML/JS/CSS/MD/JSON), **kein** Nix-Code, keine Patches.
5. `secrets/` = alles mit Keys/Verschlüsselung (`*.age`, `rules.nix`,
   `ssh-keys.nix`).
6. Keine Build-Artefakte committen (`result`, `__pycache__`, `out/`, `*.vsix`).

## Architektur in einem Satz

Hexagonal, so weit Nix das trägt: `hosts/` = Policy, `modules/options/` =
Ports, `modules/nixos/*` und `modules/home/{cli,gui}` = Adapter,
`packages/ assets/ secrets/` = geteilter Kern. Details und Migrationsplan:
[`.agents/decisions/0001-repo-layout.md`](.agents/decisions/0001-repo-layout.md).

## WIP (Stand 2026-11-30)

| Thema | Stand | Nächster Schritt |
|---|---|---|
| **Hub-Dashboard** | `assets/hub/index.html` entfernt; `https://jannis.nix-dev.link/` antwortet bewusst `404` | Eigenes Repo anlegen, als Flake-Input einbinden, `modules/host/nginx.nix` → `root = "${hubPkg}";` |
| **Repo-Layout E2–E4** | E1 erledigt (Patches, Paketordner, `secrets/`) | E2 `overlays/` splitten → E3 `modules/nixos/{base,services,desktop,web}` → E4 `modules/home/{cli,gui,common}` |
| **Sunshine** | läuft, aber unaufgeräumt: Portal-Patches in `overlays.nix` (Zeilen ~90–120), `sunshine-display-mode` als Klimmzug für adaptive Auflösung, `modules/host/sunshine.nix` ~400 Zeilen | Gesamtreview: was ist noch nötig (Sunshine-Version, Portal-Patches, Display-Mode) und was fällt weg |
| **kdbx-keychain-Keyfile-Host** | vereinfacht: beide Manifeste aus einem Basis-Attributset (`packages/kdbx-keychain-keyfile-host/`), Chrome-Manifest bleibt nötig (Chromium/Helium) | Nur noch prüfen, ob `allowed_extensions` im Chrome-Manifest wirklich schadet |
| **SQL-Viewer-Extension** | Repo `Jannis789/vscode-sql-ext` (public), initialer Commit; im Web-IDE **nicht** installiert | Entscheiden: VSIX per CLI in `~/.local/share/vscode-insiders-web/extensions` oder `buildVscodeExtension` im Modul |
| **Web-IDE-Settings** | Fix drin: Seed schreibt `data/Machine/settings.json` (User-Settings werden vom Browser-Client ignoriert) | nach dem nächsten Switch gegenprüfen |
| **Secret-Scan** | `gitleaks` nur ad hoc (Setup liegt in `~/workspace/nixvim/scripts/secret-scan.sh`) | `.gitleaks.toml` + Workflow hier ergänzen, Allowlist für `assets/web-terminal/vendor/` |
| **agenix `secrets/rules.nix`** | verschoben und vervollständigt (`nixos-secrets-token.age` fehlte), wird aber von **nichts** importiert | Entweder in `modules/host/agenix.nix` einbinden oder als reine Ops-Notiz kennzeichnen |
