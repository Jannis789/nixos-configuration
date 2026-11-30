# .agents/ — Agent-Kontext für dieses Repo

Hier liegt, was ein Agent (goose, Claude, Copilot, …) über **dieses Repo**
wissen muss und was nicht in den globalen Kontext gehört. Einstieg ist
[`../AGENTS.md`](../AGENTS.md).

| Pfad | Zweck |
|---|---|
| `decisions/` | Architektur-Entscheidungen als ADRs (`NNNN-titel.md`), mit Kontext, Entscheidung, Konsequenzen. Gilt, bis widerrufen. |
| `skills/` | Repo-lokale Skills im `SKILL.md`-Format (YAML-Frontmatter + Markdown), falls ein Wissen nur hier sinnvoll ist. |

## Abgrenzung zu den globalen Skills

Die globalen Skills liegen unter `~/.agents/skills` (verwaltet per
home-manager, siehe `modules/solid-skills.nix` und `modules/goose.nix`):
`solid`, `terminal-browser`, `goose-doc-guide`, `web-search`.
Die gelten überall — **nicht** hier duplizieren.

Faustregel:

- Gilt für jede NixOS-/Home-Manager-Arbeit → globaler Skill.
- Gilt nur für diesen Host/dieses Repo (Ports, Pfade, ADRs, WIP) → `.agents/`.

## Regeln für Einträge

- Eine Entscheidung = eine Datei, nummeriert, nie nachträglich umgeschrieben;
  geänderte Meinung = neuer ADR, der den alten ablöst.
- Keine Secrets, keine Klartext-Keys, keine Host-spezifischen Tokens.
- WIP gehört **nicht** hierher, sondern in `AGENTS.md` (eine Liste, ein Ort).
