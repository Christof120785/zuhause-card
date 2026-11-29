"""Baut aus frontend/ eine einzelne Vorschau-Datei, die ohne Server läuft."""
from pathlib import Path

H = Path(__file__).resolve().parent
html = (H / "frontend/index.html").read_text(encoding="utf-8")
css = (H / "frontend/hud.css").read_text(encoding="utf-8")
js = (H / "frontend/app.js").read_text(encoding="utf-8")

SHIM = r"""
/* Vorschau: ersetzt Server und Mikrofon durch Beispiele. Der übrige Code ist unverändert. */
(() => {
  const ANTWORT = {
    wetter: 'Vier Grad und bedeckt, Sir. Für den Weg zum Auto reicht es, für mehr würde ich eine Jacke empfehlen.',
    termin: 'Drei Termine heute, Sir: um halb zehn die Abstimmung Projekt Nord, um eins der Zahnarzt, abends der Vereinsabend.',
    mail: 'Vier ungelesene. Wichtig ist nur Herr Becker, er fragt nach einem Termin am Donnerstag um zehn. Soll ich zusagen?',
    haus: 'Im Haus ist alles ruhig, Sir. Zwei Komma vier Kilowatt aus der Sonne, die Akkus bei fünfundachtzig Prozent, alle Türen zu.',
  };
  function wahl(text) {
    const t = text.toLowerCase();
    if (/wetter|kalt|warm|regn/.test(t)) return ANTWORT.wetter;
    if (/termin|heute an|kalender/.test(t)) return ANTWORT.termin;
    if (/mail|post/.test(t)) return ANTWORT.mail;
    if (/haus|strom|akku/.test(t)) return ANTWORT.haus;
    return 'Das ist die Vorschau, Sir, hier antworte ich nach Drehbuch. Auf Ihrem Rechner übernimmt das Claude.';
  }
  function ton(text) {                       /* kurzer Ton, damit sich der Kern bewegt */
    const rate = 22050, dauer = Math.min(4, .9 + text.length * .035), n = rate * dauer | 0;
    const buf = new ArrayBuffer(44 + n * 2), v = new DataView(buf);
    const s = (o, t) => [...t].forEach((c, i) => v.setUint8(o + i, c.charCodeAt(0)));
    s(0, 'RIFF'); v.setUint32(4, 36 + n * 2, true); s(8, 'WAVEfmt ');
    v.setUint32(16, 16, true); v.setUint16(20, 1, true); v.setUint16(22, 1, true);
    v.setUint32(24, rate, true); v.setUint32(28, rate * 2, true); v.setUint16(32, 2, true);
    v.setUint16(34, 16, true); s(36, 'data'); v.setUint32(40, n * 2, true);
    for (let i = 0; i < n; i++) {
      const tt = i / rate, silbe = .5 + .5 * Math.sin(tt * 11);
      const h = Math.min(1, tt * 6) * Math.min(1, (dauer - tt) * 4);
      v.setInt16(44 + i * 2, 12000 * silbe * h * Math.sin(2 * Math.PI * 140 * tt), true);
    }
    return new Blob([buf], {type: 'audio/wav'});
  }
  const J = (o) => new Response(JSON.stringify(o), {headers: {'Content-Type': 'application/json'}});
  window.fetch = async (url, opt) => {
    const koerper = opt && opt.body ? JSON.parse(opt.body) : {};
    if (url.endsWith('/api/status')) return J({name: 'Christof', anrede: 'Sir', llm: true, tts: true,
      modell: 'claude-haiku-5-5', tokens_heute: {ein: 1840, aus: 320}, probebetrieb: true});
    if (url.endsWith('/api/reset')) return J({ok: true});
    if (url.endsWith('/api/chat')) {
      await new Promise((r) => setTimeout(r, 900));
      return J({text: wahl(koerper.text), modell: 'vorschau'});
    }
    if (url.endsWith('/api/tts')) return new Response(ton(koerper.text), {headers: {'Content-Type': 'audio/wav'}});
    return J({});
  };
  /* Mikrofon nachstellen: der echte Ablauf bleibt, nur das Gehörte ist erfunden */
  const SAETZE = ['Jarvis, was steht heute an?', 'Und wie ist das Wetter?', 'Fass meine Mails zusammen'];
  let i = 0;
  const FakeSR = class {
    start() {
      this._t = setTimeout(() => {
        const text = SAETZE[i++ % SAETZE.length];
        this.onresult && this.onresult({results: [[{transcript: text}]]});
        this.onend && this.onend();
      }, 1700);
    }
    stop() { clearTimeout(this._t); this.onend && this.onend(); }
    abort() { clearTimeout(this._t); }
  };
  window.webkitSpeechRecognition = FakeSR;
  window.SpeechRecognition = FakeSR;
})();
"""

html = html.replace('<link rel="stylesheet" href="/static/hud.css">', f"<style>\n{css}\n</style>")
html = html.replace('<script src="/static/app.js"></script>',
                    f"<script>{SHIM}</script>\n<script>\n{js}\n</script>")
html = html.replace("<title>JARVIS</title>", "<title>Jarvis PC Vorschau</title>")
html = html.replace('<span class="ver">v0.6</span>', '<span class="ver">v0.6</span>\n    <span class="dienst an" style="color:var(--amber)">VORSCHAU</span>')
(H / "vorschau.html").write_text(html, encoding="utf-8")
print("vorschau.html:", len(html), "Zeichen")
