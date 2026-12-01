## `terminal-browser` — Dateisystem

Echter Browser im Terminal: `tb <url>` ist der Standardweg — platziert automatisch richtig (webterm → neuer Tab, sonst adaptiver Split; tmux ist auf diesem Host überall Substrat). Manuell: `terminal-browser open <url> [--split right|down]` (nativ über tmux-Adapter). Steuerung: `terminal-browser ls --all --json`, dann `terminal-browser action --browser <key> -- snapshot|click|fill|eval`; TTY-freie Shells: `tb-open <url>`.
