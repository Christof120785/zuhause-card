/* JARVIS – Oberfläche: Spracherkennung, Gespräch, Stimme, Kern-Animation. */
(() => {
'use strict';

const $ = (id) => document.getElementById(id);
const zustandEl = $('zustand'), protokoll = $('protokoll'), hinweis = $('hinweis');
let anrede = 'Sir';

/* ---------- Kern (Canvas) ------------------------------------------------ */
const c = $('kern'), x = c.getContext('2d'), W = c.width, M = W / 2;
const ruhig = matchMedia('(prefers-reduced-motion: reduce)').matches;
let t = 0, modus = 'bereit', pegel = 0, pegelZiel = 0;
let audioCtx = null, analyser = null, quelle = null;
const staub = Array.from({length: 110}, () => ({
  a: Math.random() * 6.283, r: 170 + Math.random() * 310,
  s: (Math.random() * .004 + .001) * (Math.random() < .5 ? -1 : 1), z: Math.random() * 2 + .5,
}));

function ring(r, w, a0, len, farbe) {
  x.beginPath(); x.arc(M, M, r, a0, a0 + len);
  x.lineWidth = w; x.strokeStyle = farbe; x.shadowColor = farbe; x.shadowBlur = 18;
  x.stroke(); x.shadowBlur = 0;
}

function zeichne() {
  x.clearRect(0, 0, W, W);
  const hoert = modus === 'hoert', denkt = modus === 'denkt';
  const leucht = hoert ? 'rgba(255,190,110,' : 'rgba(0,216,255,';
  const puls = 1 + Math.sin(t * 2) * .035 + pegel * .22;

  const g = x.createRadialGradient(M, M, 0, M, M, 270 * puls);
  g.addColorStop(0, 'rgba(225,250,255,.95)');
  g.addColorStop(.18, leucht + (.55 + pegel * .4) + ')');
  g.addColorStop(.5, 'rgba(0,130,190,.16)');
  g.addColorStop(1, 'rgba(0,0,0,0)');
  x.fillStyle = g; x.beginPath(); x.arc(M, M, 270 * puls, 0, 6.283); x.fill();

  for (let k = 0; k < 3; k++) {
    x.save(); x.translate(M, M);
    x.rotate(t * (k % 2 ? -.6 : .4) * (1 + (denkt ? 3 : 0)) + k * 2.09);
    x.beginPath(); x.moveTo(0, -60); x.lineTo(17, -19); x.lineTo(-17, -19); x.closePath();
    x.fillStyle = 'rgba(205,242,255,.85)'; x.fill(); x.restore();
  }
  ring(98, 4, 0, 6.283, 'rgba(205,242,255,.9)');
  for (let s = 0; s < 10; s++) ring(155, 16, t * .5 * (1 + (denkt ? 2.5 : 0)) + s * .628, .42, leucht + '.5)');
  ring(212, 2, -t * .3, 4.4, leucht + '.7)');
  ring(228, 2, -t * .3 + 4.6, 1.2, 'rgba(255,181,71,.8)');

  /* Wellenring: zeigt die Lautstärke der Stimme bzw. das Zuhören */
  if (pegel > .02 || hoert) {
    const amp = (hoert ? 16 : 54) * Math.max(pegel, hoert ? .35 : 0);
    x.beginPath();
    for (let p = 0; p <= 200; p++) {
      const a = p / 200 * 6.283;
      const r = 252 + amp * (.45 + .55 * Math.sin(a * 7 + t * 9) * Math.sin(a * 3 - t * 5));
      const px = M + Math.cos(a) * r, py = M + Math.sin(a) * r;
      p ? x.lineTo(px, py) : x.moveTo(px, py);
    }
    x.closePath(); x.lineWidth = 2.5;
    x.strokeStyle = hoert ? 'rgba(255,181,71,.85)' : 'rgba(205,242,255,.85)';
    x.shadowColor = x.strokeStyle; x.shadowBlur = 16; x.stroke(); x.shadowBlur = 0;
  }
  for (let m = 0; m < 72; m++) {
    const a = m * .0873 + t * .08, r1 = 276, r2 = m % 6 ? 286 : 300;
    x.beginPath(); x.moveTo(M + Math.cos(a) * r1, M + Math.sin(a) * r1);
    x.lineTo(M + Math.cos(a) * r2, M + Math.sin(a) * r2);
    x.strokeStyle = leucht + '.45)'; x.lineWidth = 2; x.stroke();
  }
  ring(348, 1.5, t * .15, 5.2, leucht + '.32)');
  ring(420, 6, -t * .12, .9, leucht + '.5)');
  ring(420, 6, -t * .12 + 3.14, .9, leucht + '.5)');
  if (denkt) for (let d = 0; d < 3; d++) ring(462, 3, t * 2 + d * 2.09, .5, 'rgba(255,181,71,.7)');
  ring(496, 1, 0, 6.283, leucht + '.14)');
  for (const p of staub) {
    p.a += p.s * (1 + pegel * 4 + (denkt ? 2 : 0));
    x.fillStyle = 'rgba(160,232,255,.7)';
    x.fillRect(M + Math.cos(p.a) * p.r, M + Math.sin(p.a) * p.r, p.z * 2, p.z * 2);
  }
}

function schleife() {
  t += .016;
  pegel += (pegelZiel - pegel) * .25;
  if (!analyser) pegelZiel = Math.max(0, pegelZiel - .03);
  zeichne();
  if (!ruhig) requestAnimationFrame(schleife);
}
schleife();

function setze(m) {
  modus = m;
  zustandEl.className = 'zustand' + (m === 'hoert' ? ' hoert' : '');
  zustandEl.textContent = {
    bereit: 'BEREIT', hoert: 'HÖRT ZU', denkt: 'ARBEITET', spricht: 'SPRICHT', aus: 'GETRENNT',
  }[m] || 'BEREIT';
  if (ruhig) zeichne();
}

/* ---------- Uhr ---------------------------------------------------------- */
function uhrTick() {
  const d = new Date();
  $('uhr').textContent = d.toLocaleTimeString('de-DE', {hour: '2-digit', minute: '2-digit'});
  $('datum').textContent = d.toLocaleDateString('de-DE', {weekday: 'long', day: 'numeric', month: 'long'});
  const h = d.getHours();
  $('gruss').textContent = `${h < 5 ? 'Noch wach' : h < 11 ? 'Guten Morgen' : h < 18 ? 'Guten Tag' : 'Guten Abend'}, ${anrede}.`;
}
uhrTick(); setInterval(uhrTick, 20000);

/* ---------- Protokoll ---------------------------------------------------- */
function zeile(wer, klasse) {
  const d = document.createElement('div');
  d.className = 'satz ' + klasse;
  d.innerHTML = '<span class="wer"></span><span class="was"></span>';
  d.querySelector('.wer').textContent = wer;
  protokoll.appendChild(d);
  protokoll.scrollTop = protokoll.scrollHeight;
  return d.querySelector('.was');
}
function sagIch(text, perStimme) {
  zeile(perStimme ? '● ICH' : 'ICH', 'ich').textContent = text;
}
function tippe(el, text) {              /* Schreibmaschine */
  if (ruhig) { el.textContent = text; return; }
  el.classList.add('cursor');
  let i = 0;
  const schritt = () => {
    el.textContent = text.slice(0, i += 2);
    protokoll.scrollTop = protokoll.scrollHeight;
    if (i < text.length) setTimeout(schritt, 16);
    else el.classList.remove('cursor');
  };
  schritt();
}

/* ---------- Stimme abspielen (mit Pegel für den Kern) -------------------- */
async function spiele(blob) {
  audioCtx = audioCtx || new (window.AudioContext || window.webkitAudioContext)();
  if (audioCtx.state === 'suspended') await audioCtx.resume();
  const puffer = await audioCtx.decodeAudioData(await blob.arrayBuffer());
  stoppeTon();
  analyser = audioCtx.createAnalyser();
  analyser.fftSize = 256;
  const daten = new Uint8Array(analyser.frequencyBinCount);
  quelle = audioCtx.createBufferSource();
  quelle.buffer = puffer;
  quelle.connect(analyser).connect(audioCtx.destination);
  const messen = () => {
    if (!analyser) return;
    analyser.getByteFrequencyData(daten);
    let s = 0; for (const v of daten) s += v;
    pegelZiel = Math.min(1, (s / daten.length) / 70);
    requestAnimationFrame(messen);
  };
  return new Promise((fertig) => {
    quelle.onended = () => { analyser = null; quelle = null; pegelZiel = 0; fertig(); };
    quelle.start(); messen();
  });
}
function stoppeTon() {
  if (quelle) { try { quelle.onended = null; quelle.stop(); } catch (e) {} }
  quelle = null; analyser = null; pegelZiel = 0;
}

/* ---------- Gespräch ----------------------------------------------------- */
let beschaeftigt = false;
async function sende(text, perStimme) {
  text = (text || '').trim();
  if (!text || beschaeftigt) return;
  beschaeftigt = true;
  stoppeTon(); stoppWachwort();
  if (erkennung) { try { erkennung.abort(); } catch (e) {} erkennung = null; mikroAnzeige(false); }
  sagIch(text, perStimme);
  setze('denkt');
  try {
    const r = await fetch('/api/chat', {
      method: 'POST', headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({text}),
    });
    const j = await r.json();
    if (j.fehler) { zeile('JARVIS', 'fehler').textContent = j.fehler; setze('bereit'); return; }
    const el = zeile('JARVIS', 'er');
    tippe(el, j.text);
    setze('spricht');
    await vorlesen(j.text);
  } catch (e) {
    zeile('JARVIS', 'fehler').textContent = 'Der Jarvis-Dienst antwortet nicht.';
    setze('aus');
  } finally {
    beschaeftigt = false;
    if (modus !== 'aus') setze('bereit');
    status();
    if (wachwortAn) startWachwort();
  }
}
async function vorlesen(text) {
  try {
    const r = await fetch('/api/tts', {
      method: 'POST', headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({text}),
    });
    if (!r.ok) { melde('Stimme nicht verfügbar – Antwort steht unten.', true); return; }
    await spiele(await r.blob());
  } catch (e) { melde('Stimme nicht verfügbar – Antwort steht unten.', true); }
}
function melde(text, warnen) {
  hinweis.textContent = text || '';
  hinweis.className = 'hinweis' + (warnen ? ' warn' : '');
}

/* ---------- Spracherkennung --------------------------------------------- */
const SR = window.SpeechRecognition || window.webkitSpeechRecognition;
const mikro = $('mikro'), mikroTxt = $('mikroTxt'), wachBtn = $('wach');
let erkennung = null, wachErkennung = null, wachwortAn = false;

function mikroAnzeige(an) {
  mikro.classList.toggle('an', an);
  mikroTxt.textContent = an ? 'HÖRT ZU' : 'SPRECHEN';
}
function keinMikro(ev) {
  const grund = !SR ? 'Spracherkennung gibt es nur in Chrome oder Edge. Tippen geht immer.'
    : !window.isSecureContext ? 'Mikrofon braucht localhost oder https.'
    : ev && ev.error === 'not-allowed' ? 'Mikrofon ist gesperrt. In Chrome erlauben und neu laden.'
    : 'Spracherkennung gestoppt: ' + ((ev && ev.error) || 'unbekannt');
  melde(grund, true);
  mikroAnzeige(false);
  if (modus !== 'aus') setze('bereit');
}
function hoerEinmal() {
  if (!SR || !window.isSecureContext) return keinMikro();
  stoppeTon(); stoppWachwort();
  erkennung = new SR();
  erkennung.lang = 'de-DE'; erkennung.interimResults = true; erkennung.maxAlternatives = 1;
  let letzter = '';
  mikroAnzeige(true); setze('hoert');
  erkennung.onresult = (ev) => {
    letzter = Array.from(ev.results).map((r) => r[0].transcript).join('');
    zustandEl.textContent = 'HÖRT ZU · ' + letzter.toUpperCase().slice(-38);
  };
  erkennung.onerror = (ev) => { if (!['no-speech', 'aborted'].includes(ev.error)) keinMikro(ev); };
  erkennung.onend = () => {
    mikroAnzeige(false); erkennung = null;
    if (letzter.trim()) sende(letzter, true);
    else { setze('bereit'); if (wachwortAn) startWachwort(); }
  };
  try { erkennung.start(); } catch (e) { keinMikro(); }
}
function startWachwort() {
  if (!wachwortAn || erkennung || beschaeftigt || !SR) return;
  try {
    wachErkennung = new SR();
    wachErkennung.lang = 'de-DE'; wachErkennung.continuous = true; wachErkennung.interimResults = false;
    wachErkennung.onresult = (ev) => {
      const text = ev.results[ev.results.length - 1][0].transcript;
      const m = text.match(/(?:hey |ok |hallo )?jarvis[,.!]?\s*(.*)/i);
      if (!m) return;
      stoppWachwort();
      if (m[1] && m[1].trim().length > 3) sende(m[1], true); else hoerEinmal();
    };
    wachErkennung.onerror = (ev) => {
      if (ev.error === 'not-allowed') { wachwortAn = false; wachBtn.setAttribute('aria-pressed', 'false'); keinMikro(ev); }
    };
    wachErkennung.onend = () => {
      wachErkennung = null;
      if (wachwortAn && !erkennung && !beschaeftigt && modus !== 'spricht') setTimeout(startWachwort, 300);
    };
    wachErkennung.start();
  } catch (e) {}
}
function stoppWachwort() {
  if (!wachErkennung) return;
  const w = wachErkennung; wachErkennung = null;
  w.onend = null; try { w.abort(); } catch (e) {}
}

mikro.addEventListener('click', () => { if (erkennung) erkennung.stop(); else if (!beschaeftigt) hoerEinmal(); });
wachBtn.addEventListener('click', () => {
  if (!SR || !window.isSecureContext) return keinMikro();
  wachwortAn = !wachwortAn;
  wachBtn.setAttribute('aria-pressed', String(wachwortAn));
  melde(wachwortAn ? 'Wachwort an: sag „Jarvis …“, solange diese Seite offen ist.' : '');
  wachwortAn ? startWachwort() : stoppWachwort();
});
$('form').addEventListener('submit', (e) => {
  e.preventDefault();
  const f = $('feld'); const v = f.value; f.value = ''; sende(v, false);
});
$('neu').addEventListener('click', async () => {
  if (beschaeftigt) return;
  stoppeTon();
  await fetch('/api/reset', {method: 'POST'});
  protokoll.innerHTML = '';
  zeile('JARVIS', 'er').textContent = `Neues Gespräch. Womit kann ich dienen, ${anrede}?`;
});
addEventListener('keydown', (e) => {
  if (e.key === 'Escape') { stoppeTon(); if (erkennung) erkennung.stop(); setze('bereit'); }
});

/* ---------- Status ------------------------------------------------------- */
function ampel(id, an) {
  const el = $(id);
  el.classList.toggle('an', !!an);
  el.classList.toggle('aus', !an);
}
async function status() {
  try {
    const s = await (await fetch('/api/status')).json();
    anrede = s.anrede || 'Sir';
    ampel('dLLM', s.llm); ampel('dTTS', s.tts);
    $('tkEin').textContent = (s.tokens_heute?.ein ?? 0).toLocaleString('de-DE');
    $('tkAus').textContent = (s.tokens_heute?.aus ?? 0).toLocaleString('de-DE');
    return s;
  } catch (e) { setze('aus'); return null; }
}

(async () => {
  const s = await status();
  if (!s) { zeile('JARVIS', 'fehler').textContent = 'Der Jarvis-Dienst antwortet nicht.'; return; }
  uhrTick();
  const fehlt = [!s.llm && 'Anthropic-Schlüssel', !s.tts && 'ElevenLabs-Schlüssel'].filter(Boolean);
  if (fehlt.length) melde('Es fehlt noch: ' + fehlt.join(' und ') + ' (python onboarding.py)', true);
  else if (s.probebetrieb) melde('Probebetrieb: feste Antworten, Ton statt Stimme.', true);
  zeile('JARVIS', 'er').textContent = s.llm
    ? `Zu Diensten, ${anrede}. Sprechen Sie, oder tippen Sie unten.`
    : `Ich bin da, ${anrede}, aber ohne Schlüssel bleibe ich stumm.`;
  setze('bereit');
})();
})();
