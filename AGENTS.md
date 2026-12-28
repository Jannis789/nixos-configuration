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
prüft das Format hart (`nix fmt` lokal vor dem Push — CI committet nicht
selbst). `v2` hat Branch Protection: nur PRs mit grünen `eval`- und
`format`-Checks lassen sich mergen.

## Arbeitsweise

- Branch von `v2`, PR gegen `v2`, **Squash-Merge** (Historie bleibt linear).
- Eine Etappe pro PR, Gate = Eval (und bei Verhaltensänderung ein Switch).
- Nur Pfade/Importe verschieben und Verhalten ändern nie im selben Commit.
- Neue Dateien müssen gestaged sein, sonst sind sie für das Flake unsichtbar.
- `nix eval` statt „wird schon": Pfadfehler fallen erst beim Eval auf.
- PR **erst im Chat zeigen**, nicht direkt mergen.

## Harte Regeln

1. **Keine Klartext-Secrets** im Repo und **nichts per Interpolation in den
   Nix-Store** (`.drv`, Build-Logs und Store-Pfade sind world-readable).
   Keys zur Laufzeit aus `/run/agenix/…` lesen.
2. `hosts/*/hardware-configuration.nix` ist generiert — nicht editieren.
3. Patches ausschließlich in `assets/patches/`.
4. `assets/` = Daten (HTML/JS/CSS/MD/JSON) — **kein** Nix-Code. Einzige
   Ausnahme: `assets/patches/` (`*.patch` sind Build-Inputs).
5. `secrets/` = alles mit Keys/Verschlüsselung (`*.age`, `rules.nix`,
   `ssh-keys.nix`).
6. Keine Build-Artefakte committen (`result`, `__pycache__`, `out/`, `*.vsix`).
7. Adapter kennen einander nicht: gemeinsames Verhalten über eine Option in
   `modules/options/`, nicht durch Import des anderen Adapter-Moduls.
8. Das Hub-Dashboard (`/`) lebt **nicht** in diesem Repo, sondern in
   `Jannis789/web-control-monitor` (Flake-Input `hub`). Web-Inhalte mit
   eigenem Lebenszyklus gehören dort hin, nicht nach `assets/`.
9. Eigene Pakete werden nach `packages/` gelegt und über
   `overlays/local.nix` als `pkgs.local.<name>` sichtbar gemacht. Module und
   Hosts benutzen nur `pkgs.local.<name>` — **kein** `callPackage ../../packages/…`
   außerhalb von `overlays/`. Prüfen:
   `grep -rn '../packages/' --include='*.nix' modules hosts` muss leer sein.

## Architektur in einem Satz

Hexagonal, so weit Nix das trägt: `hosts/` = Policy, `modules/options/` =
Ports, `modules/nixos/*` und `modules/home/{cli,gui,common,web}` = Adapter,
`packages/ overlays/ assets/ secrets/` = geteilter Kern. Details:
[`.agents/decisions/0001-repo-layout.md`](.agents/decisions/0001-repo-layout.md).

## WIP (Stand 2026-11-30)

| Thema | Stand | Nächster Schritt |
|---|---|---|
| **Hub-Dashboard** | eigenes Repo `Jannis789/web-control-monitor` (nur `index.html` + README), als Flake-Input `hub` (`flake = false`) gepinnt; `services.hub.dashboardRoot = inputs.hub` in `hosts/jannis/configuration.nix`, nginx liefert es unter `/` hinter Authelia | Inhalt dort ändern, dann `nix flake update hub` + Switch. Ohne Option bleibt `/` = `404` |
| **Deploy-Pending** | keiner — Host steht auf `v2` (Switch am 2026-12-05, enthält #4, #5, #6) | — |
| **Sunshine** | läuft, aber unaufgeräumt: Portal-Patches in `overlays/remote-desktop.nix`, `sunshine-display-mode` als Klimmzug für adaptive Auflösung, `modules/nixos/desktop/remote/sunshine.nix` ~400 Zeilen | Gesamtreview: was ist noch nötig (Sunshine-Version, Portal-Patches, Display-Mode) und was fällt weg |
| **kdbx-keychain-Keyfile-Host** | vereinfacht: beide Manifeste aus einem Basis-Attributset (`packages/kdbx-keychain-keyfile-host/`), Chrome-Manifest bleibt nötig (Chromium/Helium) | Nur noch prüfen, ob `allowed_extensions` im Chrome-Manifest wirklich schadet |
| **SQL-Viewer-Extension** | Repo `Jannis789/vscode-sql-ext` (public), initialer Commit; im Web-IDE **nicht** installiert | Entscheiden: VSIX per CLI in `~/.local/share/vscode-insiders-web/extensions` oder `buildVscodeExtension` im Modul |
| **Web-IDE-Settings** | Fix drin: Seed schreibt `data/User/` **und** `data/Machine/settings.json` (User-Settings werden vom Browser-Client ignoriert); Source kommt aus `modules/options/vscode-insiders.nix` | nach dem nächsten Switch gegenprüfen |
| **Secret-Scan** | `gitleaks` nur ad hoc (Setup liegt in `~/workspace/nixvim/scripts/secret-scan.sh`); Fund im Repo ist ein FP in `assets/web-terminal/vendor/` | `.gitleaks.toml` + Workflow hier ergänzen, Allowlist für `assets/web-terminal/vendor/` |
| **agenix `secrets/rules.nix`** | verschoben und vervollständigt (`nixos-secrets-token.age` fehlte), wird aber von **nichts** importiert | Entweder in `modules/nixos/services/agenix.nix` einbinden oder als reine Ops-Notiz kennzeichnen |
| **Overwatch + FSR4** | Steam-Version braucht AMDs DLLs im Gameordner (`~/.local/share/Steam/steamapps/common/Overwatch`): `amd_fidelityfx_upscaler_dx12.dll` (4.1.2), `_loader_dx12.dll` (2.3.0), `_framegeneration_dx12.dll` (4.0.2) aus dem **AMD FSR SDK 2.4.0** (`Kits/FidelityFX/signedbin/`; 4.1 kann seit 2.4.0 RDNA2 = RX 6000). Bewusst **manuell** kopiert: Steam-Verzeichnis, nicht verwaltbar, und Nexus-Download bräuchte einen Account. Altstand liegt in `.fsr4-backup/`. Overwatch ist in `~/.local/share/Steam/config/config.vdf` (AppID `2357570`) fest auf **Proton-CachyOS Latest** gemappt — `Proton-GE Latest` verlangt die nicht installierte Runtime `4185400` und endet in „Compatibility tool failed“ (AppError_51) | Nach jedem Steam-/Game-Update prüfen, ob die DLLs wieder überschrieben sind (dann neu kopieren); `PROTON_FSR4_UPGRADE=1` in den Launch-Options ist damit überflüssig |
