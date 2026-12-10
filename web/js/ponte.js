// Ponte tra la TV (Godot, versione web) e il resto: stanza su Firebase, telefoni, salvataggio, suoni, QR code.
// Godot lo usa con JavaScriptBridge.get_interface("FR"). Tutto passa come testo JSON.
import { creaRete, nuovoCodice, RADICE, BASE } from './rete.js';
import { suona } from './suoni.js';

const coda = [];
const q = new URLSearchParams(location.search);
let rete = null;
let codice = '';
let stacca = [];
let ultimiSegreti = {};

function base() {
  return location.href.split('?')[0].split('#')[0].replace(/index\.html$/, '');
}
async function pronta() {
  if (!rete) { const r = creaRete(); await r.init(); rete = r; }
  return rete;
}

window.FR = {
  codice() { return codice; },
  parametri() { return JSON.stringify(Object.fromEntries(q)); },
  preleva() {
    if (!coda.length) return '[]';
    const s = JSON.stringify(coda);
    coda.length = 0;
    return s;
  },
  // collega la rete e cerca una partita salvata da riprendere
  async inizia() {
    try {
      await pronta();
      let salvato = '';
      try { const s = await rete.get(`${BASE}/salvataggi/${rete.uid}`); salvato = s?.stato || ''; } catch (e) { /* nessun salvataggio */ }
      coda.push({ e: 'pronto', uid: rete.uid, salvato });
    } catch (e) {
      console.error(e);
      coda.push({ e: 'errore', msg: String(e?.message || e) });
    }
  },
  async avvia(riprendi) {
    try {
      await pronta();
      for (const f of stacca) { try { f(); } catch (e) { /* ok */ } }
      stacca = [];
      let c = '';
      const vecchi = {};
      if (riprendi) {
        const h = await rete.get(`${RADICE}/${riprendi}/host`);
        if (h === rete.uid) {
          c = riprendi;
          const a = await rete.get(`${RADICE}/${c}/acts`);
          for (const k of Object.keys(a || {})) vecchi[k] = 1;
        }
      }
      const ripresa = !!c;
      if (!c) {
        for (let i = 0; i < 30 && !c; i++) {
          const k = nuovoCodice();
          const h = await rete.get(`${RADICE}/${k}/host`);
          if (!h) c = k;
        }
        await rete.set(`${RADICE}/${c}/host`, rete.uid);
        await rete.set(`${RADICE}/${c}/created`, Date.now());
      }
      codice = c;
      ultimiSegreti = {};
      const url = base() + 'telefono.html?s=' + c + (q.get('rete') === 'locale' ? '&rete=locale' : '');
      coda.push({ e: 'stanza', codice: c, url, uid: rete.uid, ripresa });
      const posto = (k, v) => coda.push({ e: 'posto', s: Number(k), uid: v?.uid || '', nome: v?.name || '', foto: typeof v?.foto === 'string' && v.foto.length < 60000 ? v.foto : '' });
      stacca.push(rete.onFigli(`${RADICE}/${c}/seats`, {
        aggiunto: posto, cambiato: posto,
        tolto: (k) => coda.push({ e: 'via', s: Number(k) }),
      }));
      stacca.push(rete.onFigli(`${RADICE}/${c}/acts`, {
        aggiunto: (k, v) => { if (!vecchi[k] && v) coda.push({ e: 'atto', s: Number(v.s), k: String(v.k || ''), v: String(v.v ?? '') }); },
      }));
    } catch (e) {
      console.error(e);
      coda.push({ e: 'errore', msg: String(e?.message || e) });
    }
  },
  // segreti dei giocatori: uno per posto, velato, in rooms/<codice>/labels/<posto> (lo scrive solo il tavolo)
  segreti(j) {
    if (!rete || !codice) return;
    let m = {};
    try { m = JSON.parse(j); } catch (e) { return; }
    for (const k of Object.keys(m)) {
      if (ultimiSegreti[k] === m[k]) continue;
      ultimiSegreti[k] = m[k];
      rete.set(`${RADICE}/${codice}/labels/${k}`, m[k]).catch((e) => console.warn(e));
    }
  },
  stato(j) { if (rete && codice) rete.set(`${RADICE}/${codice}/game`, j).catch((e) => console.warn(e)); },
  togli(s) { if (rete && codice) rete.remove(`${RADICE}/${codice}/seats/${s}`).catch((e) => console.warn(e)); },
  // partita salvata su Firebase (la legge solo chi l'ha scritta)
  salvaRemoto(j) {
    if (!rete) return;
    const p = `${BASE}/salvataggi/${rete.uid}`;
    (j ? rete.set(p, { stato: j, t: Date.now() }) : rete.remove(p)).catch((e) => console.warn(e));
  },
  suono(n) { suona(n); },
  // il Narratore parla (sintesi vocale del browser, voce italiana)
  parla(testo, attiva) {
    try {
      if (!('speechSynthesis' in window)) return;
      if (!attiva) { speechSynthesis.cancel(); return; }
      const u = new SpeechSynthesisUtterance(testo);
      u.lang = 'it-IT';
      const voci = speechSynthesis.getVoices().filter((v) => v.lang && v.lang.toLowerCase().startsWith('it'));
      const pref = voci.find((v) => /alice|federica|luca|paola|google/i.test(v.name)) || voci[0];
      if (pref) u.voice = pref;
      u.rate = 0.94; u.pitch = 0.9; u.volume = 1;
      speechSynthesis.speak(u);
    } catch (e) { /* ok */ }
  },
  parlaOccupato() { try { return !!(window.speechSynthesis && (speechSynthesis.speaking || speechSynthesis.pending)); } catch (e) { return false; } },
  schermoIntero() {
    const d = document.documentElement;
    try {
      if (document.fullscreenElement || document.webkitFullscreenElement) (document.exitFullscreen || document.webkitExitFullscreen).call(document);
      else (d.requestFullscreen || d.webkitRequestFullscreen).call(d);
    } catch (e) { /* ok */ }
  },
  qr(testo) {
    /* global qrcode */
    try {
      const qq = qrcode(0, 'M');
      qq.addData(testo);
      qq.make();
      const n = qq.getModuleCount();
      let s = '';
      for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) s += qq.isDark(y, x) ? '1' : '0';
      return s;
    } catch (e) { return ''; }
  },
  salva(k, v) { try { if (v) localStorage.setItem(k, v); else localStorage.removeItem(k); } catch (e) { /* ok */ } },
  carica(k) { try { return localStorage.getItem(k) || ''; } catch (e) { return ''; } },
};
