#!/usr/bin/env node
/**
 * web-term — Web-Terminal mit xterm.js (DOM-Renderer: echtes DOM-Text-
 * Rendering, kein Canvas) und tmux-gestützten persistenten Tabs.
 *
 * Server-Basis: @ghostty-web/demo (MIT, https://github.com/coder/ghostty-web),
 * erweitert um:
 *   - Tab-Verwaltung über tmux-Sessions (list/create/rename/kill via REST)
 *   - Laufzeit-Persistenz: Beim WS-Trennen wird nur detachiert — die tmux-
 *     Session (und damit die Shell mit allen Programmen) läuft weiter und
 *     wird beim nächsten Attach per Full-Redraw neu gezeichnet. Überlebt
 *     Reload, Tab-Schließen und Browser-Neustart; nach einem Reboot weg.
 *   - Same-Origin-Token-Absicherung wie im Demo-Server (Defense-in-Depth
 *     hinter Authelia/nginx — der Dienst lauscht nur auf 127.0.0.1).
 *
 * Konfiguration ausschließlich über ENV:
 *   WEBTERM_PORT           (default 8765)
 *   WEBTERM_HOST           (default 127.0.0.1)
 *   WEBTERM_SHELL          Login-Shell für neue Tabs (default "bash")
 *   WEBTERM_TMUX_PREFIX    Session-Präfix (default "webterm")
 *   WEBTERM_MAX_TABS       (default 32)
 *   WEBTERM_INDEX          Pfad zu index.html (default: neben server.mjs)
 *   WEBTERM_DIST           Pfad zu ghostty-web/dist (default: node_modules)
 *   GHOSTTY_ALLOWED_HOSTS  kommagetrennte Hostnames, z. B. jannis.nix-dev.link
 *   TMUX                   wird intern immer entfernt
 */

import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { execFile } from 'node:child_process';
import { homedir } from 'node:os';
import { randomBytes } from 'node:crypto';
import { fileURLToPath } from 'node:url';

import pty from '@lydell/node-pty';
import { WebSocketServer } from 'ws';

const __dirname = path.dirname(fileURLToPath(import.meta.url));

// ---------------------------------------------------------------------------
// Konfiguration
// ---------------------------------------------------------------------------

function intEnv(name, fallback) {
  const v = Number.parseInt(process.env[name] ?? '', 10);
  return Number.isInteger(v) && v > 0 ? v : fallback;
}

const PORT = intEnv('WEBTERM_PORT', 8765);
const HOST = process.env.WEBTERM_HOST || '127.0.0.1';
const SHELL = process.env.WEBTERM_SHELL || 'bash';
const TMUX_PREFIX = (process.env.WEBTERM_TMUX_PREFIX || 'webterm').replace(/[^A-Za-z0-9_-]/g, '') || 'webterm';
const MAX_TABS = intEnv('WEBTERM_MAX_TABS', 32);
const INDEX_HTML = process.env.WEBTERM_INDEX || path.join(__dirname, 'index.html');
// Statische Assets: Frontend (index.html) + gepinnte Vendor-Artefakte im
// Repo (assets/web-terminal/vendor/). Das webterm-Standalone-Bundle ist
// ein IIFE mit dem Global `WebTerm` und enthält xterm.js 6.1.0-beta
// (DOM-Renderer), addon-fit, unicode-graphemes, Kitty-Overlay und
// Transports gebündelt — keine Import-Map, keine Module-Auflösung.
const VENDOR_DIR = path.join(__dirname, 'vendor');
const VENDOR_FILES = {
  '/vendor/xterm.css': ['xterm.css', '.css'],
};
const VENDOR_WEBTERM_DIR = VENDOR_DIR + path.sep + 'webterm';

const ALLOWED_HOSTS = new Set([
  'localhost',
  '127.0.0.1',
  '::1',
  ...(process.env.GHOSTTY_ALLOWED_HOSTS || '')
    .split(',')
    .map((s) => s.trim().toLowerCase())
    .filter(Boolean),
]);

// Pro Serverlauf zufälliger Token: /api/token gibt ihn nur bei passender
// Origin/Host heraus, /ws akzeptiert nur Requests mit diesem Token. Schützt
// gegen Cross-Origin-WebSocket-Hijacking (nginx führt ohnehin Authelia aus).
const TOKEN = randomBytes(24).toString('base64url');

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
};

// ---------------------------------------------------------------------------
// tmux-Helfer — Tab-ID (6 Zeichen base36) und Anzeigename stecken im
// Session-Namen: "<prefix>-<id>-<name>". Kein eigener State auf dem Server.
// ---------------------------------------------------------------------------

const TAB_ID_RE = /^[a-z0-9]{6}$/;
const TAB_NAME_RE = /^[A-Za-z0-9_-]{1,40}$/;

const tmuxEnv = () => {
  const env = { ...process.env };
  delete env.TMUX; // wir SIND nicht in tmux und wollen es auch nicht erben
  return env;
};

function tmux(args) {
  return new Promise((resolve) => {
    execFile('tmux', args, { env: tmuxEnv(), timeout: 5000 }, (err, stdout, stderr) => {
      resolve({ ok: !err, stdout: stdout?.toString() ?? '', stderr: stderr?.toString() ?? '', err });
    });
  });
}

const sessionName = (id, name) => `${TMUX_PREFIX}-${id}-${name}`;
const parseSession = (s) => {
  const m = new RegExp(`^${TMUX_PREFIX}-([a-z0-9]{6})-(.*)$`).exec(s);
  return m ? { id: m[1], name: m[2] || 'shell' } : null;
};

async function listTabs() {
  const r = await tmux(['list-sessions', '-F', '#{session_name}\t#{session_created}\t#{session_attached}']);
  if (!r.ok) return []; // kein tmux-Server aktiv = keine Tabs
  const tabs = [];
  for (const line of r.stdout.split('\n')) {
    if (!line) continue;
    const [sess, created, attached] = line.split('\t');
    const t = parseSession(sess);
    if (t) tabs.push({ id: t.id, name: t.name, created: Number(created) * 1000, clients: Number(attached) || 0 });
  }
  tabs.sort((a, b) => a.created - b.created);
  return tabs;
}

async function createTab(name, cols, rows, command) {
  const tabs = await listTabs();
  if (tabs.length >= MAX_TABS) return { error: `maximal ${MAX_TABS} Tabs` };
  if (command && (/[\x00-\x1f\x7f]/.test(command) || command.length > 500)) {
    return { error: 'command: 1–500 Zeichen ohne Steuerzeichen' };
  }
  const id = randomBytes(4).toString('base64url').toLowerCase().replace(/[^a-z0-9]/g, '').padEnd(6, '0').slice(0, 6);
  const clean = TAB_NAME_RE.test(name) ? name : 'shell';
  const args = ['new-session', '-d', '-s', sessionName(id, clean)];
  if (cols > 0 && rows > 0) args.push('-x', String(cols), '-y', String(rows));
  if (command) {
    // Attach-gated: erst ausführen, wenn ein Client den Tab öffnet.
    // Grafik-Output (z. B. Kitty-Graphics des terminal-browser) erreicht
    // nur Clients, die zum Sendezeitpunkt attached sind — detached
    // gestartet wäre für den User unsichtbar. Das Kommando reist als
    // Session-Env (-e) und wird nirgends zwischengeparsed; gelaufen wird
    // es im Pane via /bin/sh -lc: absolut (der Service-PATH enthält kein
    // sh) und als Login-Shell (/etc/profile liefert den User-PATH —
    // sonst findet das Kommando keine User-Tools wie terminal-browser).
    args.push('-e', `WEBTERM_TAB_COMMAND=${command}`);
    args.push(
      `echo '⏳ Befehl startet, sobald dieser Tab geöffnet wird …'; ` +
        `while [ "$(tmux display-message -p -t "$TMUX_PANE" '#{session_attached}')" = 0 ]; do sleep 0.3; done; ` +
        `exec /bin/sh -lc "$WEBTERM_TAB_COMMAND"`
    );
  } else {
    args.push(`${SHELL} -l`);
  }
  const r = await tmux(args);
  return r.ok ? { id, name: clean } : { error: r.stderr.trim() || 'tmux new-session fehlgeschlagen' };
}

async function renameTab(id, name) {
  if (!TAB_ID_RE.test(id) || !TAB_NAME_RE.test(name)) return { error: 'ungültige ID oder Name' };
  const tabs = await listTabs();
  const tab = tabs.find((t) => t.id === id);
  if (!tab) return { error: 'Tab nicht gefunden' };
  const r = await tmux(['rename-session', '-t', sessionName(id, tab.name), sessionName(id, name)]);
  return r.ok ? { id, name } : { error: r.stderr.trim() || 'rename fehlgeschlagen' };
}

async function killTab(id) {
  if (!TAB_ID_RE.test(id)) return { error: 'ungültige ID' };
  const tabs = await listTabs();
  const tab = tabs.find((t) => t.id === id);
  if (!tab) return { error: 'Tab nicht gefunden' };
  const r = await tmux(['kill-session', '-t', sessionName(id, tab.name)]);
  return r.ok ? { id } : { error: r.stderr.trim() || 'kill fehlgeschlagen' };
}

// ---------------------------------------------------------------------------
// Auth (wie @ghostty-web/demo: Host- und Origin-Prüfung, Token)
// ---------------------------------------------------------------------------

function hostnameOf(header) {
  if (typeof header !== 'string' || !header) return null;
  let host = header.split(',')[0].trim().toLowerCase();
  const bracket = host.startsWith('[') ? host.indexOf(']') : -1;
  if (bracket !== -1) return host.slice(1, bracket) || null;
  const colon = host.lastIndexOf(':');
  if (colon !== -1 && !host.includes(']')) host = host.slice(0, colon);
  return host || null;
}

function originHostname(header) {
  if (typeof header !== 'string' || !header) return null;
  try {
    return new URL(header).hostname.toLowerCase();
  } catch {
    return null;
  }
}

// Host-Prüfung immer; Origin-Prüfung nur, wenn der Browser einen sendet.
// Wichtig: Same-origin GET-fetches (api/token) tragen NICHTS Origin-Header —
// dort darf sein Fehlen also nicht ablehnen. Bei WebSocket-Upgrades senden
// Browser Origin dagegen immer → dort ist er Pflicht (requireOrigin).
function checkOrigin(req, requireOrigin = false) {
  const host = hostnameOf(req.headers.host);
  if (!host || !ALLOWED_HOSTS.has(host)) return false;
  const origin = originHostname(req.headers.origin);
  if (origin) return ALLOWED_HOSTS.has(origin);
  return !requireOrigin;
}

// ---------------------------------------------------------------------------
// HTTP-Server
// ---------------------------------------------------------------------------

const httpServer = http.createServer((req, res) => {
  const url = new URL(req.url || '/', 'http://127.0.0.1');
  const pathname = decodeURIComponent(url.pathname);

  // --- /api/token: Same-Origin-Token für den WS-Handshake ---
  if (pathname === '/api/token') {
    if (!checkOrigin(req)) {
      res.writeHead(403, { 'Content-Type': 'text/plain; charset=utf-8' });
      res.end('Forbidden');
      return;
    }
    res.writeHead(200, {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store',
      'X-Content-Type-Options': 'nosniff',
    });
    res.end(JSON.stringify({ token: TOKEN }));
    return;
  }

  // --- /api/tabs: Tab-Verwaltung (alle Requests laufen hinter Authelia) ---
  if (pathname === '/api/tabs' || pathname.startsWith('/api/tabs/')) {
    const readBody = () =>
      new Promise((resolve) => {
        let body = '';
        req.on('data', (c) => {
          body += c;
          if (body.length > 4096) req.destroy();
        });
        req.on('end', () => resolve(body));
        req.on('error', () => resolve(''));
      });

    const json = (code, obj) => {
      res.writeHead(code, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
      res.end(JSON.stringify(obj));
    };

    (async () => {
      if (pathname === '/api/tabs' && req.method === 'GET') {
        json(200, await listTabs());
        return;
      }
      if (pathname === '/api/tabs' && req.method === 'POST') {
        const body = JSON.parse((await readBody()) || '{}');
        const command = typeof body.command === 'string' ? body.command.trim() : '';
        const r = await createTab(body.name, body.cols | 0, body.rows | 0, command || undefined);
        if (!r.error) broadcast({ type: 'tabs_changed' });
        json(r.error ? 400 : 200, r.error ? { error: r.error } : r);
        return;
      }
      const ma = /^\/api\/tabs\/([a-z0-9]{6})\/activate$/.exec(pathname);
      if (ma && req.method === 'POST') {
        // Tab-Fokus an alle Clients broadcasten — das Frontend switched
        // dorthin, Attach-Gate-Kommandos starten damit ohne Nutzerklick.
        const tabs = await listTabs();
        if (!tabs.some((t) => t.id === ma[1])) {
          json(404, { error: 'Tab nicht gefunden' });
          return;
        }
        broadcast({ type: 'tab_activated', id: ma[1] });
        json(200, { id: ma[1] });
        return;
      }
      const m = /^\/api\/tabs\/([a-z0-9]{6})$/.exec(pathname);
      if (m && req.method === 'DELETE') {
        const r = await killTab(m[1]);
        if (!r.error) broadcast({ type: 'tabs_changed' });
        json(r.error ? 404 : 200, r);
        return;
      }
      if (m && req.method === 'PATCH') {
        const body = JSON.parse((await readBody()) || '{}');
        // PATCH ist rename-only: name hart validieren — sonst landet ein
        // Literal-"undefined" als Tab-Name (gemessen mit {"active":true}).
        if (typeof body.name !== 'string' || !TAB_NAME_RE.test(body.name)) {
          json(400, { error: 'name: 1–40 Zeichen [A-Za-z0-9_-] — PATCH ist rename-only' });
          return;
        }
        const r = await renameTab(m[1], body.name);
        if (!r.error) broadcast({ type: 'tabs_changed' });
        json(r.error ? 400 : 200, r.error ? { error: r.error } : r);
        return;
      }
      json(405, { error: 'Method Not Allowed' });
    })().catch((e) => json(400, { error: String(e?.message || e) }));
    return;
  }

  // --- Statische Assets ---
  if (pathname === '/' || pathname === '/index.html') {
    fs.readFile(INDEX_HTML, (err, data) => {
      if (err) {
        res.writeHead(500);
        res.end('index.html fehlt');
        return;
      }
      res.writeHead(200, { 'Content-Type': MIME_TYPES['.html'], 'Cache-Control': 'no-cache' });
      res.end(data);
    });
    return;
  }

  if (VENDOR_FILES[pathname]) {
    const [rel, ext] = VENDOR_FILES[pathname];
    const filePath = path.resolve(VENDOR_DIR, rel);
    if (!filePath.startsWith(VENDOR_DIR + path.sep)) {
      res.writeHead(403);
      res.end('Forbidden');
      return;
    }
    fs.readFile(filePath, (err, data) => {
      if (err) {
        res.writeHead(404);
        res.end('Not Found');
        return;
      }
      res.writeHead(200, {
        'Content-Type': MIME_TYPES[ext] || 'application/octet-stream',
        'Cache-Control': 'no-cache',
      });
      res.end(data);
    });
    return;
  }

  if (pathname.startsWith('/vendor/webterm/')) {
    const rel = pathname.slice('/vendor/webterm/'.length);
    const base = VENDOR_WEBTERM_DIR;
    const filePath = path.resolve(base, rel);
    if (!filePath.startsWith(base + path.sep)) {
      res.writeHead(403);
      res.end('Forbidden');
      return;
    }
    fs.readFile(filePath, (err, data) => {
      if (err) {
        res.writeHead(404);
        res.end('Not Found');
        return;
      }
      res.writeHead(200, {
        'Content-Type': MIME_TYPES[path.extname(filePath)] || 'application/octet-stream',
        'Cache-Control': 'no-cache',
      });
      res.end(data);
    });
    return;
  }

  res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
  res.end('Not Found');
});

// ---------------------------------------------------------------------------
// WebSocket → tmux-Attach
// ---------------------------------------------------------------------------

const wss = new WebSocketServer({ noServer: true });
const sessions = new Map(); // ws → { pty, sess }

// Control-Broadcast an alle attached WS-Clients — treibt Tabs-Refresh und
// Tab-Fokus im Frontend an, ohne Polling. JSON-Strings; das Frontend
// fängt bekannte types ab und schreibt sie NICHT ins Terminal.
function broadcast(msg) {
  const data = JSON.stringify(msg);
  for (const ws of sessions.keys()) {
    if (ws.readyState === ws.OPEN) ws.send(data);
  }
}

function rejectUpgrade(socket, status, reason) {
  if (socket.destroyed) return;
  const body = reason + '\n';
  socket.write(
    `HTTP/1.1 ${status} ${reason}\r\n` +
      'Connection: close\r\n' +
      'Content-Type: text/plain; charset=utf-8\r\n' +
      `Content-Length: ${Buffer.byteLength(body)}\r\n` +
      '\r\n' +
      body,
  );
  socket.destroy();
}

httpServer.on('upgrade', (req, socket, head) => {
  let url;
  try {
    url = new URL(req.url || '/', 'http://127.0.0.1');
  } catch {
    rejectUpgrade(socket, 400, 'Bad Request');
    return;
  }
  if (url.pathname !== '/ws') {
    socket.destroy();
    return;
  }
  if (!checkOrigin(req, true) || url.searchParams.get('token') !== TOKEN) {
    rejectUpgrade(socket, 403, 'Forbidden');
    return;
  }

  const tab = url.searchParams.get('tab') || '';
  if (!TAB_ID_RE.test(tab)) {
    rejectUpgrade(socket, 400, 'Bad Request: tab');
    return;
  }

  wss.handleUpgrade(req, socket, head, (ws) => {
    wss.emit('connection', ws, req, url);
  });
});

wss.on('connection', async (ws, req, url) => {
  const cols = Math.min(Math.max(Number.parseInt(url.searchParams.get('cols') || '80') || 80, 2), 500);
  const rows = Math.min(Math.max(Number.parseInt(url.searchParams.get('rows') || '24') || 24, 2), 200);
  const tab = url.searchParams.get('tab');
  const tabs = await listTabs();
  const known = tabs.find((t) => t.id === tab);
  // -A: attach, falls die Session existiert — sonst wird sie mit dem
  // Shell-Kommando neu angelegt (nahtlos nach Service-/Reboot-Verlust).
  const sess = sessionName(tab, known ? known.name : 'shell');

  const ptyProcess = pty.spawn('tmux', ['new-session', '-A', '-s', sess, '-x', String(cols), '-y', String(rows), `${SHELL} -l`], {
    name: 'xterm-256color',
    cols,
    rows,
    cwd: homedir(),
    env: {
      ...process.env,
      TERM: 'xterm-256color',
      COLORTERM: 'truecolor',
      LANG: process.env.LANG || 'de_DE.UTF-8',
    },
  });
  sessions.set(ws, { pty: ptyProcess, sess });

  ptyProcess.onData((data) => {
    if (ws.readyState === ws.OPEN) ws.send(data);
  });

  ptyProcess.onExit(({ exitCode }) => {
    if (ws.readyState === ws.OPEN) {
      ws.send(`\r\n\x1b[33m— Sitzung beendet (exit ${exitCode}) —\x1b[0m\r\n`);
      ws.close();
    }
    sessions.delete(ws);
  });

  ws.on('message', (data) => {
    const message = data.toString('utf8');
    if (message.startsWith('{')) {
      try {
        const msg = JSON.parse(message);
        if (msg.type === 'resize' && Number.isInteger(msg.cols) && Number.isInteger(msg.rows)) {
          ptyProcess.resize(Math.min(Math.max(msg.cols, 2), 500), Math.min(Math.max(msg.rows, 2), 200));
          return;
        }
        if (msg.type === 'ping') {
          ws.send(JSON.stringify({ type: 'pong' }));
          return;
        }
      } catch {
        // kein gültiges JSON → als Eingabe an die PTY
      }
    }
    ptyProcess.write(message);
  });

  ws.on('close', () => {
    // Nur der tmux-Client stirbt — die Session (und die Shell) bleibt am Leben.
    const session = sessions.get(ws);
    if (session) {
      session.pty.kill();
      sessions.delete(ws);
    }
  });

  ws.on('error', () => {});
});

// ---------------------------------------------------------------------------
// Start
// ---------------------------------------------------------------------------

httpServer.listen(PORT, HOST, () => {
  console.log(`web-term: http://${HOST}:${PORT} (ws: /ws, tabs: /api/tabs, tmux-prefix: ${TMUX_PREFIX}, shell: ${SHELL})`);
  console.log(`web-term: erlaubte Hosts: ${[...ALLOWED_HOSTS].join(', ')}`);
});
