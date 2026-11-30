# Globaler Kontext — Skills-Index

Skills kommen aus zwei Quellen: Dateisystem in ~/.agents/skills
(home-manager) und Builtins im goose-Paket (immer ladbar, kein
Frontmatter auf Disk). Laden per `load_skill(name: <name>)`;
`load()` listet nur Recipes/Agents, KEINE Skills. Fehlt ein Skill
in der Prompt-Skillliste (z. B. kaputtes YAML-Frontmatter), bleibt
er hier trotzdem nutzbar.

Die Abschnitte unten werden aus `assets/goose/skills/*.md` zusammengesetzt
(eine Datei pro Skill, alphabetisch sortiert — neuer Skill = neue Datei).
