## `terminal-browser` — Dateisystem

Echter Browser im Terminal: `terminal-browser open <url> [--split right|down]` — läuft nativ über tmux-Adapter (tmux ist auf diesem Host überall Substrat). Präferenz: in webterm als neuer Tab, sonst adaptiver Split — Rezepte im Skill `ai-terminal-shim`. Steuerung: `terminal-browser ls --all --json`, dann `terminal-browser action --browser <key> -- snapshot|click|fill|eval`; TTY-freie Shells: `tb-open <url>`.
