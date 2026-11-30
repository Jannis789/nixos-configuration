# webterm — gepinnte Build-Artefakte

`webterm.standalone.global.js` von https://github.com/Gaurav-Gosain/webterm
(MIT), gebaut mit `npm ci && npm run build` (tsup, Stand main@2026-11-30).
Das Paket ist nicht auf npm veröffentlicht; deshalb liegt der Build-Output
hier im Repo statt dass der Flake das Projekt selbst baut.

Das Standalone-Bundle ist ein IIFE und definiert das Global `WebTerm`
(Klasse `WebTerm.WebTerm` + Transports + `WebTerm.mobile`). Es enthält
ALLES gebündelt — xterm.js 6.1.0-beta (DOM-Renderer), addon-fit,
addon-unicode-graphemes, Kitty-Graphics-Overlay (APC via
parser.registerApcHandler), Kitty-Keyboard-Protocol, OSC-52-Clipboard —
deshalb braucht es keine Import-Map und keine Module-Auflösung.

Daneben: `webterm.css` (webterm-Styles) und `../xterm.css` (xterm-Grund-
Styles, ebenfalls aus 6.1.0-beta.290).

Nicht im Bundle: vtgl (~900 KB GPU-Renderer, eigener Standalone) —
wir rendern DOM.
