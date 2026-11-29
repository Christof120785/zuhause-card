// Jarvis-Dienst: nimmt Text von der Jarvis-Seite an und reicht ihn an Claude Code (headless) weiter.
// Läuft hinter Home-Assistant-Ingress: HA übernimmt Login und HTTPS, hier kommen nur Anfragen vom Supervisor an.
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const { spawn } = require('child_process');

const PORT = 8099;
const WWW = path.join(__dirname, 'www');
const DATA = process.env.HOME || '/data';
const CWD = process.env.JARVIS_CWD || '/config';
const STATE_FILE = path.join(DATA, 'jarvis-state.json');
const CLAUDE = process.env.JARVIS_CLAUDE_BIN || 'claude';
const ALLOW_ANY_IP = process.env.JARVIS_ALLOW_ANY_IP === '1'; // nur zum Testen ohne HA
const INGRESS_IP = '172.30.32.2';
const TIMEOUT_MS = 10 * 60 * 1000;

const CONFIRM_SENTENCE = 'Soll ich das umsetzen?';
const SYSTEM = [
  'Du bist Jarvis, der Sprach-Assistent von Christof. Du bist Claude Code und arbeitest im Home-Assistant-Ordner /config.',
  'Sprich Christof mit Namen und „Sie“ an, höflich-trocken wie ein Butler, auf Deutsch, kurz.',
  'Beginne jede Antwort mit ein bis zwei kurzen Sätzen ohne Markdown, die vorgelesen werden. Code, Tabellen und Details danach.',
  'Zustände von Home Assistant liest du mit dem Befehl `ha-state` (alle) oder `ha-state <entity_id>` (eine Entität).',
  `Vor JEDER Änderung (Dateien, Automationen, Geräte schalten, Neustarts) zeigst du, was du tun willst, und beendest die Antwort mit genau dem Satz: „${CONFIRM_SENTENCE}“ Ohne Christofs Ja änderst du nichts.`,
  'Wenn Christof zugestimmt hat: zuerst ein Backup der betroffenen Dateien anlegen (Ordner /config/backup-jarvis/ mit Datum), dann umsetzen, prüfen und kurz berichten, wo das Backup liegt.',
  'Es gelten alle Regeln aus /config/CLAUDE.md. Nichts löschen ohne Rückfrage, keine Passwörter oder Schlüssel in Dateien schreiben, die Karte custom:zuhause-card nicht ändern.',
].join('\n');

const READ_TOOLS = ['Read', 'Grep', 'Glob', 'WebSearch', 'WebFetch', 'Bash(ha-state:*)', 'Bash(ha-state)'];
const WRITE_TOOLS = ['Read', 'Grep', 'Glob', 'WebSearch', 'WebFetch', 'Edit', 'Write', 'Bash'];

let state = { session: null, pending: false };
try { state = Object.assign(state, JSON.parse(fs.readFileSync(STATE_FILE, 'utf8'))); } catch (e) {}
const save = () => { try { fs.writeFileSync(STATE_FILE, JSON.stringify(state)); } catch (e) {} };
let busy = false;

function runClaude(text, allowWrite) {
  return new Promise((resolve) => {
    const args = ['-p', text, '--output-format', 'json', '--append-system-prompt', SYSTEM,
      '--allowedTools', (allowWrite ? WRITE_TOOLS : READ_TOOLS).join(',')];
    if (allowWrite) args.push('--permission-mode', 'acceptEdits');
    if (state.session) args.push('--resume', state.session);
    if (process.env.JARVIS_MODEL) args.push('--model', process.env.JARVIS_MODEL);
    const p = spawn(CLAUDE, args, { cwd: CWD, env: process.env });
    let out = '', err = '';
    const timer = setTimeout(() => p.kill('SIGTERM'), TIMEOUT_MS);
    p.stdout.on('data', (d) => (out += d));
    p.stderr.on('data', (d) => (err += d));
    p.on('error', (e) => { clearTimeout(timer); resolve({ ok: false, error: 'Claude Code nicht gefunden: ' + e.message }); });
    p.on('close', (code) => {
      clearTimeout(timer);
      try {
        const j = JSON.parse(out.trim().split('\n').pop());
        resolve({ ok: !j.is_error, text: String(j.result || ''), session: j.session_id, error: j.is_error ? String(j.result || 'Fehler') : null });
      } catch (e) {
        resolve({ ok: false, error: (err || out || 'Keine Antwort (Code ' + code + ')').slice(-800) });
      }
    });
  });
}

// Erster Absatz ohne Code/Markdown = gesprochener Teil
function spokenPart(md) {
  const first = md.replace(/```[\s\S]*?```/g, '').trim().split(/\n\s*\n/)[0] || '';
  return first.replace(/[*_`#>|]/g, '').replace(/\[(.*?)\]\(.*?\)/g, '$1').replace(/\s+/g, ' ').trim().slice(0, 400);
}

// Piper über die Home-Assistant-API: erst URL holen, dann die Audiodatei
function core(method, p, body) {
  return new Promise((resolve, reject) => {
    const data = body ? Buffer.from(JSON.stringify(body)) : null;
    const r = http.request({ host: 'supervisor', path: '/core' + p, method, timeout: 30000,
      headers: Object.assign({ Authorization: 'Bearer ' + process.env.SUPERVISOR_TOKEN }, data ? { 'Content-Type': 'application/json', 'Content-Length': data.length } : {}) }, (res) => {
      const chunks = []; res.on('data', (c) => chunks.push(c));
      res.on('end', () => res.statusCode < 300 ? resolve({ buf: Buffer.concat(chunks), type: res.headers['content-type'] || 'audio/mpeg' }) : reject(new Error('HTTP ' + res.statusCode)));
    });
    r.on('error', reject); r.on('timeout', () => r.destroy(new Error('Zeitüberschreitung')));
    if (data) r.write(data); r.end();
  });
}
async function tts(text, voice) {
  const u = await core('POST', '/api/tts_get_url', { engine_id: 'tts.piper', message: text, language: 'de_DE', options: { voice } });
  const j = JSON.parse(u.buf.toString());
  return core('GET', j.path);
}

function send(res, code, body, type) {
  res.writeHead(code, { 'Content-Type': type || 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
  res.end(typeof body === 'string' || Buffer.isBuffer(body) ? body : JSON.stringify(body));
}

const server = http.createServer((req, res) => {
  const ip = (req.socket.remoteAddress || '').replace('::ffff:', '');
  if (!ALLOW_ANY_IP && ip !== INGRESS_IP) return send(res, 403, { error: 'Nur über Home Assistant erreichbar' });
  const url = req.url.split('?')[0];

  if (req.method === 'GET' && url === '/api/status') {
    return send(res, 200, { busy, pending: state.pending, session: !!state.session, token: !!process.env.CLAUDE_CODE_OAUTH_TOKEN });
  }
  if (req.method === 'POST' && url === '/api/reset') {
    state = { session: null, pending: false }; save();
    return send(res, 200, { ok: true });
  }
  if (req.method === 'POST' && url === '/api/chat') {
    let body = '';
    req.on('data', (d) => { body += d; if (body.length > 20000) req.destroy(); });
    req.on('end', async () => {
      let msg; try { msg = JSON.parse(body); } catch (e) { return send(res, 400, { error: 'Ungültige Anfrage' }); }
      const text = String(msg.text || '').trim();
      if (!text) return send(res, 400, { error: 'Leere Nachricht' });
      if (busy) return send(res, 409, { error: 'Ich arbeite noch an der letzten Aufgabe.' });
      const allowWrite = state.pending && msg.confirm === true;
      busy = true;
      const r = await runClaude(text, allowWrite);
      busy = false;
      if (r.session) state.session = r.session;
      if (!r.ok) { state.pending = false; save(); return send(res, 200, { ok: false, error: r.error }); }
      state.pending = r.text.includes(CONFIRM_SENTENCE.replace('?', ''));
      save();
      send(res, 200, { ok: true, text: r.text, speak: spokenPart(r.text), ask: state.pending, wrote: allowWrite });
    });
    return;
  }
  // Sprachausgabe über Piper (Home Assistant TTS), Audio wird durchgereicht
  if (req.method === 'GET' && url === '/api/tts') {
    const q = new URLSearchParams(req.url.split('?')[1] || '');
    const text = String(q.get('text') || '').slice(0, 600).trim();
    const voice = /^de_DE-[a-z_]+-(x_low|low|medium|high)$/.test(q.get('voice') || '') ? q.get('voice') : 'de_DE-thorsten-high';
    if (!text) return send(res, 400, { error: 'Kein Text' });
    return tts(text, voice).then((a) => {
      res.writeHead(200, { 'Content-Type': a.type, 'Cache-Control': 'no-store', 'Content-Length': a.buf.length });
      res.end(a.buf);
    }).catch((e) => send(res, 502, { error: 'Sprachausgabe nicht verfügbar: ' + e.message }));
  }
  if (req.method === 'GET') {
    const f = url === '/' ? 'index.html' : url.replace(/^\/+/, '');
    const fp = path.join(WWW, path.normalize(f));
    if (!fp.startsWith(WWW)) return send(res, 404, 'Nicht gefunden', 'text/plain');
    return fs.readFile(fp, (e, buf) => {
      if (e) return send(res, 404, 'Nicht gefunden', 'text/plain');
      const t = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.css': 'text/css', '.svg': 'image/svg+xml', '.json': 'application/json' }[path.extname(fp)] || 'application/octet-stream';
      send(res, 200, buf, t);
    });
  }
  send(res, 404, { error: 'Nicht gefunden' });
});
server.listen(PORT, () => console.log('Jarvis hört auf Port ' + PORT + ', Arbeitsordner ' + CWD));
