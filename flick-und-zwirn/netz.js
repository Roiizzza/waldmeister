// Online-Modus: direkte Verbindung zwischen zwei Browsern (WebRTC über PeerJS, siehe peerjs.min.js).
(function () {
  'use strict';
  const PRE = 'flick-und-zwirn-', ABC = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  const par = new URLSearchParams(location.search);
  const ich = Math.random().toString(36).slice(2);
  let q = [], peer = null, conn = null, art = '', code = '', letzte = 0, versuch = 0, partner = '', offen = false, box = null, takt = 0;
  const opt = { debug: 0 };
  const lokal = par.get('peer'); // nur zum Testen auf dem eigenen Rechner
  if (lokal && /^\d+$/.test(lokal) && location.hostname === 'localhost') Object.assign(opt, { host: 'localhost', port: +lokal, path: '/' });

  function ereignis(t) { q.push(JSON.stringify({ t })); }
  function text(s) { const e = box && box.querySelector('.fz-status'); if (e) e.textContent = s; }

  function bau() {
    const css = document.createElement('style');
    css.textContent = `#fz{position:fixed;inset:0;z-index:20;display:flex;align-items:center;justify-content:center;background:#1b1d33b8;font:600 17px Fredoka,system-ui,sans-serif;color:#33304a;touch-action:manipulation}
#fz[hidden]{display:none}#fz .k{background:#fff6e6;border-radius:26px;padding:20px 26px;width:min(430px,88vw);max-height:92vh;overflow:auto;text-align:center;box-sizing:border-box}
#fz h2{margin:0 0 6px;font-size:24px}#fz p{margin:6px 0 12px;font-weight:500}#fz button{font:inherit;border:0;border-radius:16px;padding:13px 18px;margin:5px;background:#ef6b57;color:#fff;cursor:pointer}
#fz button.b{background:#2f8f94}#fz button.g{background:#e3d8c3;color:#33304a}#fz .c{font-size:44px;letter-spacing:.18em;margin:4px 0 4px .18em}
#fz input{font:inherit;font-size:30px;width:6.2em;text-align:center;letter-spacing:.15em;text-transform:uppercase;border:3px solid #2f8f94;border-radius:16px;padding:8px;background:#fff;color:#33304a}`;
    document.head.appendChild(css);
    box = document.createElement('div'); box.id = 'fz'; box.hidden = true; document.body.appendChild(box);
    for (const e of ['keydown', 'keyup', 'keypress']) box.addEventListener(e, v => v.stopPropagation());
  }
  function zeig(html) {
    if (!box) bau();
    box.innerHTML = '<div class="k">' + html + '</div>'; box.hidden = false;
    box.querySelectorAll('[data-a]').forEach(b => b.onclick = () => akt[b.dataset.a]());
  }
  function zu() { if (box) box.hidden = true; const c = document.getElementById('canvas'); if (c) c.focus(); }
  function link() { return location.origin + location.pathname + '?raum=' + code; }

  const akt = {
    host() {
      code = ''; for (let i = 0; i < 4; i++) code += ABC[Math.floor(Math.random() * ABC.length)];
      art = 'host'; offen = false;
      zeig(`<h2>Dein Raum</h2><div class="c">${code}</div><p class="fz-status">Raum wird geöffnet …</p>
        ${navigator.share ? '<button data-a="teilen">Link schicken</button>' : ''}<button class="b" data-a="kopie">Link kopieren</button><br><button class="g" data-a="ende">Abbrechen</button>`);
      start();
    },
    frage() {
      zeig(`<h2>Raum betreten</h2><p>Gib den Code deines Freundes ein.</p><input maxlength="4" autocomplete="off" autocapitalize="characters" aria-label="Raumcode"><p class="fz-status">&nbsp;</p>
        <button class="b" data-a="los">Beitreten</button><button class="g" data-a="ende">Abbrechen</button>`);
      const i = box.querySelector('input'); i.focus(); i.onkeydown = e => { if (e.key === 'Enter') akt.los(); };
    },
    los() {
      const c = box.querySelector('input').value.toUpperCase().replace(/[^A-Z]/g, '');
      if (c.length !== 4) return text('Der Code hat vier Buchstaben.');
      beitreten(c);
    },
    teilen() { navigator.share({ title: 'Flick & Zwirn', text: 'Spiel mit mir Flick & Zwirn! Raum ' + code, url: link() }).catch(() => {}); },
    kopie() {
      const ok = () => text('Link kopiert. Schick ihn deinem Freund!');
      if (navigator.clipboard) navigator.clipboard.writeText(link()).then(ok, () => text(link())); else text(link());
    },
    ende() { schluss(); zu(); ereignis('_abbruch'); }
  };

  function beitreten(c) {
    code = c; art = 'gast'; offen = false; versuch = 0;
    zeig(`<h2>Raum ${code}</h2><p class="fz-status">Verbinde …</p><button class="g" data-a="ende">Abbrechen</button>`);
    start();
  }

  function start() {
    if (peer) { const p = peer; peer = null; p.destroy(); }
    if (typeof Peer === 'undefined') return text('Online-Modus konnte nicht geladen werden. Lade die Seite neu.');
    const p = peer = art === 'host' ? new Peer(PRE + code, opt) : new Peer(opt);
    p.on('open', () => { if (p !== peer) return; if (art === 'host') text('Warte auf deinen Freund …'); else waehle(); });
    p.on('connection', c => {
      if (p !== peer) return c.close();
      const wer = c.metadata && c.metadata.ich;
      if (partner && wer !== partner && conn && conn.open && Date.now() - letzte < 15000) {
        c.on('open', () => { c.send('{"t":"_voll"}'); setTimeout(() => c.close(), 500); });
        return;
      }
      partner = wer; nimm(c);
    });
    p.on('disconnected', () => { if (p === peer && !p.destroyed) setTimeout(() => { if (p === peer && !p.destroyed && p.disconnected) p.reconnect(); }, 1500); });
    p.on('error', e => {
      if (p !== peer) return;
      if (e.type === 'peer-unavailable') text('Raum ' + code + ' ist gerade nicht offen. Ich versuche es weiter …');
      else if (e.type === 'unavailable-id') { text('Raum wird neu geöffnet …'); setTimeout(() => { if (p === peer) start(); }, 3000); }
      else { text('Verbindung klappt gerade nicht. Neuer Versuch …'); setTimeout(() => { if (p === peer && (p.destroyed || !p.open)) start(); }, 3000); }
    });
    if (!takt) takt = setInterval(pruef, 1000);
  }
  function waehle() {
    if (!peer || !peer.open || art !== 'gast') return;
    versuch = Date.now();
    nimm(peer.connect(PRE + code, { reliable: true, serialization: 'raw', metadata: { ich } }));
  }
  function nimm(c) {
    const alt = conn; conn = c;
    if (alt && alt !== c) alt.close();
    const auf = () => { if (c !== conn) return; letzte = Date.now(); offen = true; zu(); ereignis('_auf'); };
    if (c.open) auf(); else c.on('open', auf);
    c.on('data', d => {
      if (c !== conn) return;
      letzte = Date.now(); d = String(d);
      if (d === '{"t":"_voll"}') { schluss(); zeig('<h2>Raum ist voll</h2><p>Hier spielen schon zwei.</p><button class="g" data-a="ende">Zurück</button>'); return; }
      if (d.length < 4000) q.push(d);
      if (q.length > 400) q = q.slice(-200);
    });
    c.on('close', () => { if (c === conn) { conn = null; ereignis('_weg'); } });
  }
  // Gast wählt neu, wenn die Verbindung hängt (z. B. weil das Handy kurz gesperrt war)
  function pruef() {
    if (!art || document.hidden) return;
    if (peer && !peer.destroyed && peer.disconnected && offen) peer.reconnect();
    if (art === 'gast' && Date.now() - versuch > 7000 && (!conn || !conn.open || Date.now() - letzte > 7000)) {
      if (!peer || peer.destroyed) start(); else waehle();
    }
  }
  function schluss() {
    art = ''; partner = ''; offen = false; clearInterval(takt); takt = 0; q = [];
    if (conn) { const c = conn; conn = null; c.close(); }
    if (peer) { const p = peer; peer = null; p.destroy(); }
  }

  addEventListener('DOMContentLoaded', () => {
    const d = document.createElement('div');
    d.textContent = 'Dreh dein Handy quer, dann ist alles größer.';
    d.style.cssText = 'display:none;position:fixed;left:8%;right:8%;bottom:26%;z-index:10;text-align:center;pointer-events:none;font:600 18px system-ui,sans-serif;color:#fff6e6';
    document.body.appendChild(d);
    const m = matchMedia('(orientation: portrait)'), f = () => { d.style.display = m.matches ? 'block' : 'none'; };
    m.addEventListener('change', f); f();
  });

  window.FZ = {
    host: akt.host, frage: akt.frage, beitreten, schluss,
    send(s) { if (conn && conn.open) conn.send(s); },
    hol() { if (!q.length) return ''; const s = '[' + q.join(',') + ']'; q = []; return s; },
    stille() { return offen ? (Date.now() - letzte) / 1000 : 0; },
    raum() { const r = (par.get('raum') || '').toUpperCase(); return /^[A-Z]{4}$/.test(r) ? r : ''; },
    param(n) { return par.get(n) || ''; },
    laden() { try { return localStorage.getItem('flick-und-zwirn:save') || ''; } catch (e) { return ''; } },
    sichern(s) { try { localStorage.setItem('flick-und-zwirn:save', s); } catch (e) {} }
  };
})();
