// Il telefono del giocatore: entra nella stanza con un selfie, guarda in segreto la sua carta, risponde al Narratore
// di notte, dichiara di giorno (anche mentendo) e vota. Le regole girano sulla TV: qui arrivano lo stato pubblico e,
// velati, i segreti di questo giocatore (carta iniziale, ciò che ha scoperto, la domanda del momento).
import { creaRete, RADICE, vela, svela } from './rete.js';
import { sbloccaAudio, suona } from './suoni.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
const SUFF = q.get('rete') ? '&rete=' + q.get('rete') : '';
let rete = null;
let codice = (q.get('s') || '').toUpperCase().replace(/[^A-Z]/g, '');
let uid = '';
let nome = localStorage.getItem('ow_nome') || '';
let foto = localStorage.getItem('ow_foto') || '';
let slot = -1;
let S = null;            // stato pubblico mandato dalla TV
let mio = null;          // i miei segreti
let io = -1;             // il mio posto nella partita
let posti = {};          // posti della stanza (nomi e selfie)
let scelte = [];
let domandaVista = -1;
let inviata = -1;
let scheda = 'io';       // io | villaggio | dichiara | aiuto
let nascosto = true;     // la carta è coperta finché non la tocchi
let pagNote = 0;
let pagStoria = 0;
let R = {};              // ruoli (data/ruoli.json)
let RC = {};             // ruoli della versione classica, per regolamento (data/classico.json)
let NOTTE_C = {};
let NOTTE = [];
let ART = {};
let AI = null;           // tutorial e regole (data/aiuto.json)
let aiuto = { sez: 'tutorial', pag: 0, sel: '' };
let bozza = { r: '', info: [] };   // dichiarazione in preparazione
let passoD = null;                 // {t, p, q} pezzo di dichiarazione in costruzione
let segVelato = '';
let ascoltoSeg = -1;
let staccaSeg = null;
let ultimaFase = '';

const FASI = { rivela: 'La tua carta', notte: 'Notte', alba: 'Alba', giorno: 'Giorno', voto: 'Il voto', ballottaggio: 'Ballottaggio', fine: 'Fine' };
function classico() { return S?.modo === 'classico'; }
function info(id) { return classico() ? (RC[S.regole]?.[id] || {}) : (R[id] || {}); }
function esc(s) { return String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])); }
function img(a) { return `img/carte/${a || '_retro'}.webp`; }
function nomeR(id) { return info(id).nome || R[id]?.nome || id; }
function chiave() { return uid + ':' + codice; }
function nomeG(i) { return S?.g?.[i]?.n ?? '?'; }
function vibra(ms = 120) { if (navigator.vibrate) { try { navigator.vibrate(ms); } catch (e) { /* ok */ } } }
function atto(k, v) {
  if (!rete || slot < 0) return Promise.resolve();
  return rete.push(`${RADICE}/${codice}/acts`, { s: slot, k, v: String(v ?? ''), t: Date.now() });
}
function testata() {
  const f = S && S.fase && S.fase !== 'sala' ? ` <span class="tenue">· ${FASI[S.fase] || ''}</span>` : '';
  return `<div class="testata"><h1>Lupi Mannari${f}</h1><div class="chi">${esc(nome)}</div></div>`;
}
function tondo(i, cls = '') {
  const p = S?.g?.[i];
  const f = p && !p.b ? posti[p.s]?.foto : '';
  return f ? `<span class="tondo ${cls}"><img src="${esc(f)}" alt=""></span>` : `<span class="tondo ${cls}">${esc((p?.n || '?')[0].toUpperCase())}</span>`;
}

// ------------------------------------------------------------------ selfie
function selfieHtml() {
  return `<div class="selfie-riga"><label class="selfie">${foto ? `<img src="${foto}" alt="">` : '<span>FATTI UN SELFIE</span>'}<input type="file" accept="image/*" capture="user" id="scatto" hidden></label>
    <p class="tenue">${foto ? 'Tocca la foto per rifarla.' : 'La tua faccia comparirà sulla TV sull\'angolo della tua carta.'}</p></div>`;
}
function legaSelfie(poi) {
  const f = app.querySelector('#scatto');
  if (f) f.onchange = (e) => scatta(e.target.files[0], poi);
}
async function scatta(file, poi) {
  if (!file) return;
  try {
    const url = URL.createObjectURL(file);
    const im = new Image();
    await new Promise((ok, ko) => { im.onload = ok; im.onerror = ko; im.src = url; });
    const lato = Math.min(im.naturalWidth, im.naturalHeight);
    const c = document.createElement('canvas');
    c.width = c.height = 160;
    c.getContext('2d').drawImage(im, (im.naturalWidth - lato) / 2, (im.naturalHeight - lato) / 2, lato, lato, 0, 0, 160, 160);
    foto = c.toDataURL('image/jpeg', 0.75);
    URL.revokeObjectURL(url);
    try { localStorage.setItem('ow_foto', foto); } catch (e) { /* ok */ }
    if (slot >= 0 && rete) rete.set(`${RADICE}/${codice}/seats/${slot}/foto`, foto).catch(() => {});
  } catch (e) { /* foto illeggibile */ }
  poi();
}
function datiPosto() { return foto ? { uid, name: nome, foto } : { uid, name: nome }; }

// ------------------------------------------------------------------ ingresso
function schermataCodice(msg = '') {
  app.innerHTML = `${testata()}<div class="ingresso">
    <img class="cop" src="img/carte/_retro.webp" alt="">
    <div class="box"><h2>Entra nel villaggio</h2>
    <p>Scrivi il codice di 4 lettere che vedi sulla TV.</p>
    <input id="cod" maxlength="4" placeholder="CODICE" autocapitalize="characters" autocomplete="off">
    <button class="grande" id="vai">ENTRA</button>${msg ? `<p class="male">${esc(msg)}</p>` : ''}</div>
    <div class="box"><h2>Sei il tavolo?</h2><p>Apri il gioco sulla TV, sull'iPad o sul computer che tutti vedono.</p>
    <a class="bottone" href="./${q.get('rete') ? '?rete=' + esc(q.get('rete')) : ''}">APRI IL TAVOLO</a></div></div>`;
  const i = app.querySelector('#cod');
  const vai = () => {
    const c = i.value.toUpperCase().replace(/[^A-Z]/g, '');
    if (c.length === 4) location.search = '?s=' + c + SUFF;
  };
  app.querySelector('#vai').onclick = vai;
  i.onkeydown = (e) => { if (e.key === 'Enter') vai(); };
}

function schermataNome(msg = '') {
  app.innerHTML = `${testata()}<div class="ingresso"><img class="cop" src="img/carte/werewolf.webp" alt="">
    <div class="box"><h2>Come ti chiami?</h2><p>Il nome comparirà sulla TV.</p>
    <input id="nome" maxlength="12" placeholder="Il tuo nome" value="${esc(nome)}" autocomplete="off">${selfieHtml()}
    <button class="grande" id="entra">ENTRA</button>${msg ? `<p class="male">${esc(msg)}</p>` : ''}</div></div>`;
  const i = app.querySelector('#nome');
  i.oninput = () => { nome = i.value.slice(0, 12); };
  legaSelfie(() => schermataNome());
  const entra = async () => {
    const n = i.value.trim().slice(0, 12);
    if (!n) return;
    nome = n;
    localStorage.setItem('ow_nome', nome);
    sbloccaAudio();
    await siediti();
  };
  app.querySelector('#entra').onclick = entra;
  i.onkeydown = (e) => { if (e.key === 'Enter') entra(); };
}

async function siediti() {
  const attuali = (await rete.get(`${RADICE}/${codice}/seats`)) || {};
  for (let i = 0; i < 15; i++) {
    if (attuali[i]?.uid === uid) { slot = i; await rete.set(`${RADICE}/${codice}/seats/${i}`, datiPosto()); disegna(); return; }
  }
  for (let i = 0; i < 15; i++) {
    if (attuali[i]) continue;
    try {
      await rete.set(`${RADICE}/${codice}/seats/${i}`, datiPosto());
      slot = i;
      rete.set(`${RADICE}/${codice}/members/${uid}`, true).catch(() => {});
      disegna();
      return;
    } catch (e) { /* posto appena preso: provo il successivo */ }
  }
  schermataNome('Il tavolo è al completo.');
}

// ------------------------------------------------------------------ sala d'attesa
function sala() {
  document.body.className = '';
  const capo = S.capo === slot;
  const o = S.opz || {};
  const n = (S.g || []).length;
  const MZ = { classico: 'Classico', daybreak: 'Daybreak', misto: 'Misto', scelto: 'Scelto', auto: 'Consigliato' };
  const modo = o.modo === 'classico' ? o.regole : 'notte';
  const GIOCHI = { notte: 'Una notte sola', ultimate: 'Classico: Ultimate Werewolf', lupus: 'Classico: Lupus in Tabula' };
  let h = `${testata()}<div class="sala">
    <div class="box"><h2>Giocatori: ${n}${n < (S.min || 3) ? ` <span class="tenue">(minimo ${S.min || 3})</span>` : ''}</h2>
    <p class="oro piccola">${esc(GIOCHI[modo])}</p>
    <div class="elenco">${(S.g || []).map((p) => `<div class="${p.s === slot ? 'oro' : ''}${p.b ? ' tenue' : ''}">${esc(p.n)}${S.punti?.[p.n] ? ` (${S.punti[p.n]})` : ''}</div>`).join('')}</div>${selfieHtml()}</div>`;
  const carte = S.carte || [];
  h += `<div class="box"><h3>Mazzo: ${esc(MZ[o.mazzo] || '')}${o.mazzo === 'misto' ? ' (carte a sorpresa)' : ` · ${carte.length} carte su ${S.servono}`}</h3>
    <div class="mini">${carte.map((c) => `<img src="${img(c)}" alt="">`).join('')}</div></div>`;
  if (capo) {
    const mazzi = modo === 'notte' ? ['classico', 'daybreak', 'misto', 'scelto'] : ['auto', 'scelto'];
    h += `<div class="box"><div class="mazzi">${[['notte', 'Una notte'], ['ultimate', 'Ultimate'], ['lupus', 'Lupus']].map(([m, t]) => `<button data-k="modo" data-v="${m}" class="${modo === m ? 'si' : ''}">${t}</button>`).join('')}</div>
      <div class="mazzi">${mazzi.map((m) => `<button data-k="mazzo" data-v="${m}" class="${o.mazzo === m ? 'si' : ''}">${MZ[m]}</button>`).join('')}</div>
      <div class="riga"><span>Giocatori finti: <b>${o.finti}</b></span><span><button class="piccolo" data-k="finti" data-v="-">-</button> <button class="piccolo" data-k="finti" data-v="+">+</button></span></div>
      <div class="riga"><span>Discussione: <b>${o.durata} min</b></span><span><button class="piccolo" data-k="durata" data-v="-">-</button> <button class="piccolo" data-k="durata" data-v="+">+</button></span></div>
      <div class="riga"><span>Voce del Narratore: <b>${o.voce ? 'sì' : 'no'}</b></span><button class="piccolo" data-k="voce">CAMBIA</button></div>
      <p class="tenue piccola">Le singole carte si scelgono toccandole sulla TV.</p></div>
      <button class="grande verde" data-k="via" ${S.ok ? '' : 'disabled'}>INIZIA LA PARTITA</button>`;
  } else {
    const c = (S.g || []).find((p) => p.s === S.capo);
    h += `<div class="box centro"><h2>Sei dentro</h2><p>Quando ci siete tutti, ${c ? esc(c.n) : 'il tavolo'} fa partire la partita. Tieni il telefono lontano dagli sguardi.</p></div>`;
  }
  h += '<button class="chiaro" id="aiutosala">TUTORIAL, REGOLE E RUOLI</button></div>';
  if (scheda === 'aiuto') h = `${testata()}<div class="principale">${aiutoHtml()}</div><button class="grande chiaro" id="chiudiaiuto">TORNA ALLA SALA</button>`;
  app.innerHTML = h;
  legaSelfie(() => disegna());
  app.querySelectorAll('[data-k]').forEach((b) => { b.onclick = () => { suona('tocca'); atto(b.dataset.k, b.dataset.v || ''); }; });
  const a = app.querySelector('#aiutosala'); if (a) a.onclick = () => { scheda = 'aiuto'; disegna(); };
  const c = app.querySelector('#chiudiaiuto'); if (c) c.onclick = () => { scheda = 'io'; disegna(); };
  collegaAiuto(app);
}

// ------------------------------------------------------------------ in partita
function faseHtml() {
  let x = '';
  if (S.fase === 'giorno' && S.tempo >= 0) x = `${classico() ? (S.regole === 'lupus' ? 'sospettati tra' : 'notte tra') : 'si vota tra'} ${Math.floor(S.tempo / 60)}:${String(S.tempo % 60).padStart(2, '0')}${S.pausa ? ' (pausa)' : ''}`;
  else if (S.fase === 'notte' && S.passo) x = `chiamato: ${nomeR(S.passo)}`;
  const num = classico() ? (S.fase === 'notte' ? ` ${S.notte}` : (['giorno', 'voto', 'ballottaggio'].includes(S.fase) ? ` ${S.giorno}` : '')) : '';
  const GUIDA = {
    rivela: 'Guarda la tua carta coprendo lo schermo, poi tocca HO VISTO.',
    notte: 'Occhi chiusi! Quando chiamano il tuo ruolo il telefono vibra e ti fa una domanda.',
    giorno: 'Discutete. In DICHIARA dici chi sei e cosa hai fatto (puoi mentire).',
    voto: 'Vota sul telefono chi uccidere.',
  };
  if (classico()) {
    GUIDA.giorno = S.regole === 'lupus' ? 'Discutete. Alla fine si votano i sospettati e poi c\'è il ballottaggio.' : 'Discutete. In VILLAGGIO puoi accusare qualcuno: si vota subito.';
    GUIDA.voto = S.regole === 'lupus' ? 'Indica il tuo sospettato.' : 'Vota SÌ o NO: più della metà dei vivi per giustiziare.';
    GUIDA.ballottaggio = 'Votano i vivi non sospettati: chi va linciato?';
    if (mio && mio.vivo === false) GUIDA.giorno = GUIDA.notte = S.regole === 'lupus' ? 'Sei un fantasma: non parli, ma voti i sospettati.' : 'Sei morto: segui la partita in silenzio.';
  }
  const g = GUIDA[S.fase] || '';
  return `<div class="fase box"><span class="t">${esc(FASI[S.fase] || '')}${num}</span><span class="x">${esc(x)}</span></div>${g ? `<div class="guida">${esc(g)}</div>` : ''}`;
}

function ioHtml() {
  if (!mio) return '<div class="box centro">Partita in corso: segui dalla TV, entrerai nella prossima.</div>';
  let h = `<div class="io ${nascosto ? 'velato' : ''}" id="tocca-io">`;
  if (nascosto) h += `<img class="carta-io" src="${img('_retro')}" alt=""><p class="tenue centro">Tocca la carta per vederla (copri lo schermo).</p>`;
  else {
    h += `<img class="carta-io" src="${img(mio.a)}" alt=""><div class="dx"><div class="nome">${esc(nomeR(mio.r))}</div>
      <div class="sq ${info(mio.r).squadra}">${esc({ villaggio: 'Villaggio', lupi: 'Lupi Mannari', conciatore: 'Conciatore', criceto: 'Gioca da solo' }[info(mio.r).squadra] || '')}</div>
      <p>${esc(info(mio.r).abilita || '')}</p>${mio.copia ? `<p class="oro">Hai copiato: ${esc(nomeR(mio.copia))}</p>` : ''}
      ${classico() ? (mio.vivo === false ? `<p class="male">${S.regole === 'lupus' ? 'Sei morto: ora sei un fantasma.' : 'Sei morto.'}</p>` : '') : '<p class="tenue piccola">È la carta che hai ricevuto all\'inizio: stanotte qualcuno potrebbe averla scambiata.</p>'}</div>`;
  }
  h += '</div>';
  h += noteHtml();
  return h;
}

function noteHtml() {
  const note = (mio?.note || []).slice().reverse();
  if (!note.length) return '';
  const per = 3;
  const pagine = Math.max(1, Math.ceil(note.length / per));
  pagNote = Math.min(pagNote, pagine - 1);
  let h = `<div class="box note"><h3>Cosa sai</h3>${note.slice(pagNote * per, pagNote * per + per).map((n) => `<div class="n">${(n.c || []).map((c) => `<img src="${c.art ? `img/artefatti/${c.art}.webp` : img(c.a)}" alt="">`).join('')}<span>${esc(n.t)}</span></div>`).join('')}`;
  if (pagine > 1) h += `<div class="pagine"><button class="piccolo" id="np" ${pagNote <= 0 ? 'disabled' : ''}>PIÙ RECENTI</button><span class="tenue">${pagNote + 1} / ${pagine}</span><button class="piccolo" id="nn" ${pagNote >= pagine - 1 ? 'disabled' : ''}>PRECEDENTI</button></div>`;
  return h + '</div>';
}

// il villaggio: chi ha detto cosa
function frase(x) {
  const n = (i) => esc(nomeG(i));
  switch (x.t) {
    case 'vista': return `ha visto la carta di ${n(x.p)}: ${esc(nomeR(x.r))}`;
    case 'centro': return `al centro c'è ${esc(nomeR(x.r))}`;
    case 'scambio': return `ha scambiato ${n(x.p)} e ${n(x.q)}`;
    case 'preso': return `ha preso la carta di ${n(x.p)}: ${esc(nomeR(x.r))}`;
    case 'dato': return `ha dato ${esc(nomeR(x.r))} del centro a ${n(x.p)}`;
    case 'mia': return `alla fine la sua carta era ${esc(nomeR(x.r))}`;
    case 'ruota': return `ha spostato le carte verso ${x.v === 's' ? 'sinistra' : 'destra'}`;
    case 'aura': return `dice che ${n(x.p)} ha agito di notte`;
    case 'sospetto': return `sospetta di ${n(x.p)}`;
    case 'lupo': return `dice che ${n(x.p)} è un Lupo!`;
    case 'umano': return `dice che ${n(x.p)} non è un Lupo`;
    case 'protetto': return `ha protetto ${n(x.p)}`;
    case 'fidato': return `si fida di ${n(x.p)}`;
    default: return '';
  }
}
function villaggioHtml() {
  let h = `<div class="villaggio">${S.g.map((p, i) => {
    const d = p.d || {};
    const r = d.r ? `<b class="oro">${esc(nomeR(d.r))}</b>` : '<span class="tenue">non ha detto chi è</span>';
    const info = [...new Set((d.info || []).map((x) => frase(x)))].slice(-3).map((x) => `<div>${x}</div>`).join('');
    const sc = p.c ? `<img class="scop" src="${img(p.c)}" alt="">` : '';
    const morto = classico() && p.v === false;
    const puoAccusare = classico() && S.regole === 'ultimate' && S.fase === 'giorno' && mio?.vivo !== false && i !== io && !morto
      && !(S.nominati || []).includes(i) && !(S.accusatori || []).includes(io);
    const acc = puoAccusare ? `<button class="piccolo rosso" data-accusa="${i}">ACCUSA</button>` : '';
    return `<div class="g ${i === io ? 'me' : ''} ${morto ? 'morto' : ''}">${tondo(i)}<div class="t"><div><b>${esc(p.n)}</b>${morto ? ' <span class="male">morto</span>' : ''} · ${r}</div><div class="info">${info}</div></div>${sc}${acc}</div>`;
  }).join('')}</div>`;
  if (S.capo === slot && S.fase === 'giorno') {
    h += `<div class="mazzi"><button data-tav="voto">${classico() ? (S.regole === 'lupus' ? 'AL VOTO' : 'FINE GIORNO') : 'VOTIAMO ORA'}</button><button data-tav="piu">+1 MIN</button><button data-tav="pausa">${S.pausa ? 'RIPRENDI' : 'PAUSA'}</button></div>`;
  }
  return h;
}

// ------------------------------------------------------------------ dichiarazione
function ruoliInGioco() {
  const u = [];
  const base = classico() ? (NOTTE_C[S.regole] || []).concat(Object.keys(RC[S.regole] || {})) : NOTTE.concat(Object.keys(R));
  for (const r of base) if ((S.mazzo || []).includes(r) && !u.includes(r)) u.push(r);
  return u;
}
function dichiaraHtml() {
  if (S.fase !== 'giorno') return '<div class="box centro"><p>Si dichiara di giorno, durante la discussione.</p></div>';
  if (classico() && mio?.vivo === false) return '<div class="box centro"><p>I morti non parlano.</p></div>';
  // scelta di un pezzo: giocatore o ruolo
  if (passoD) {
    const titoli = { vista: 'Di chi hai visto la carta?', preso: 'A chi hai preso la carta?', dato: 'A chi hai dato la carta del centro?', scambio: 'Quali due giocatori?', sospetto: 'Di chi sospetti?', fidato: 'Di chi ti fidi?',
      lupo: 'Chi hai scoperto essere un Lupo?', umano: 'Chi hai scoperto non essere un Lupo?', protetto: 'Chi hai protetto?' };
    const serveGiocatore = !['centro', 'mia'].includes(passoD.t);
    if (passoD.serveRuolo && (!serveGiocatore || passoD.p !== undefined)) {
      return `<div class="box"><h3>Che carta era?</h3><div class="griglia-r">${ruoliInGioco().map((r) => `<button class="rc" data-dr="${r}"><img src="${img(r)}" alt="">${esc(nomeR(r))}</button>`).join('')}</div>
        <button class="chiaro" id="dannulla">ANNULLA</button></div>`;
    }
    const sel = passoD.sel || [];
    return `<div class="box"><h3>${esc(titoli[passoD.t] || '')}</h3><div class="scelte nomi">${S.g.map((p, i) => i === io || (classico() && p.v === false) ? '' : `<button class="opz ${sel.includes(i) ? 'scelta' : ''}" data-dg="${i}">${esc(p.n)}</button>`).join('')}</div>
      <button class="chiaro" id="dannulla">ANNULLA</button></div>`;
  }
  let h = '';
  if (!bozza.r) {
    h += `<div class="box"><h3>Chi dici di essere?</h3><p class="tenue piccola">Puoi dire la verità o mentire. Tocca la carta.</p>
      <div class="griglia-r">${ruoliInGioco().map((r) => `<button class="rc" data-ruolo="${r}"><img src="${img(r)}" alt="">${esc(nomeR(r))}</button>`).join('')}</div>
      <button class="chiaro" data-ruolo="-">NON LO DICO, AGGIUNGO SOLO INFORMAZIONI</button></div>`;
    return h;
  }
  h += `<div class="box bozza"><div class="riga">${bozza.r !== '-' ? `<img src="${img(bozza.r)}" alt=""><b>Dico di essere: ${esc(nomeR(bozza.r))}</b>` : '<b>Non dico il ruolo</b>'}<button class="piccolo" id="dcambia">CAMBIA</button></div>
    ${bozza.info.map((x, k) => `<div class="riga info"><span>${frase(x)}</span><button class="piccolo" data-via="${k}">TOGLI</button></div>`).join('')}</div>`;
  if (classico()) {
    h += `<div class="box"><h3>Aggiungi</h3><div class="aggiungi">
      <button data-add="lupo">HO SCOPERTO UN LUPO...</button><button data-add="umano">NON È UN LUPO...</button>
      <button data-add="protetto">HO PROTETTO...</button><button data-add="sospetto">SOSPETTO DI...</button>
      <button data-add="fidato">MI FIDO DI...</button></div></div>
      <button class="grande verde" id="dinvia" ${bozza.r === '-' && !bozza.info.length ? 'disabled' : ''}>DICHIARA A TUTTI</button>`;
    return h;
  }
  h += `<div class="box"><h3>Aggiungi</h3><div class="aggiungi">
    <button data-add="vista">HO VISTO LA CARTA DI...</button><button data-add="centro">AL CENTRO C'È...</button>
    <button data-add="scambio">HO SCAMBIATO...</button><button data-add="preso">HO PRESO LA CARTA DI...</button>
    <button data-add="mia">LA MIA CARTA ORA È...</button><button data-add="dato">HO DATO LA CARTA A...</button>
    <button data-add="sospetto">SOSPETTO DI...</button><button data-add="fidato">MI FIDO DI...</button></div></div>
    <button class="grande verde" id="dinvia" ${bozza.r === '-' && !bozza.info.length ? 'disabled' : ''}>DICHIARA A TUTTI</button>`;
  return h;
}
function collegaDichiara() {
  app.querySelectorAll('[data-ruolo]').forEach((b) => { b.onclick = () => { suona('tocca'); bozza.r = b.dataset.ruolo; partita(); }; });
  const dc = app.querySelector('#dcambia'); if (dc) dc.onclick = () => { bozza.r = ''; partita(); };
  app.querySelectorAll('[data-via]').forEach((b) => { b.onclick = () => { bozza.info.splice(Number(b.dataset.via), 1); partita(); }; });
  app.querySelectorAll('[data-add]').forEach((b) => {
    b.onclick = () => {
      suona('tocca');
      const t = b.dataset.add;
      passoD = { t, serveRuolo: ['vista', 'centro', 'preso', 'mia', 'dato'].includes(t), sel: [] };
      partita();
    };
  });
  const da = app.querySelector('#dannulla'); if (da) da.onclick = () => { passoD = null; partita(); };
  app.querySelectorAll('[data-dg]').forEach((b) => {
    b.onclick = () => {
      suona('tocca');
      const i = Number(b.dataset.dg);
      if (passoD.t === 'scambio') {
        passoD.sel = passoD.sel.includes(i) ? passoD.sel.filter((x) => x !== i) : passoD.sel.concat([i]);
        if (passoD.sel.length === 2) { bozza.info.push({ t: 'scambio', p: passoD.sel[0], q: passoD.sel[1] }); passoD = null; }
      } else if (passoD.serveRuolo) passoD.p = i;
      else { bozza.info.push({ t: passoD.t, p: i }); passoD = null; }
      partita();
    };
  });
  app.querySelectorAll('[data-dr]').forEach((b) => {
    b.onclick = () => {
      suona('tocca');
      const x = { t: passoD.t, r: b.dataset.dr };
      if (passoD.p !== undefined) x.p = passoD.p;
      bozza.info.push(x);
      passoD = null;
      partita();
    };
  });
  const inv = app.querySelector('#dinvia');
  if (inv) {
    inv.onclick = () => {
      const v = { r: bozza.r === '-' ? '' : bozza.r, info: bozza.info.slice(0, 6) };
      atto('a', vela(JSON.stringify({ a: 'dichiara', v }), chiave()));
      suona('carta');
      bozza = { r: '', info: [] };
      scheda = 'villaggio';
      partita();
    };
  }
}

// ------------------------------------------------------------------ domande del Narratore
function domandaHtml(d) {
  if (d.tipo === 'visto') {
    return `<div class="box domanda visto"><h2>${esc(d.titolo)}</h2><div class="carte">${(d.carte || []).map((c) => `<figure><img src="${img(c.a)}" alt=""><figcaption>${esc(c.n)}</figcaption></figure>`).join('')}</div>
      <p class="t">${esc(d.testo)}</p><button class="grande" data-ok="1">HO VISTO</button></div>`;
  }
  let h = `<div class="box domanda"><h2>${esc(d.titolo)}</h2><p class="t">${esc(d.testo)}</p>`;
  if (d.tipo === 'centro') {
    h += `<div class="centro-carte">${d.opz.map((o) => `<button class="cc ${scelte.includes(String(o.k)) ? 'scelta' : ''}" data-s="${esc(o.k)}"><img src="${img('_retro')}" alt="">${esc(o.t)}</button>`).join('')}</div>`;
  } else if (d.tipo === 'scelta') {
    h += `<div class="scelte sino">${d.opz.map((o) => `<button class="opz ${scelte.includes(String(o.k)) ? 'scelta' : ''}" data-s="${esc(o.k)}">${esc(o.t)}</button>`).join('')}</div>`;
  } else {
    const voto = d.titolo === 'Il voto';
    h += `<div class="scelte nomi ${voto ? 'voto' : ''}">${d.opz.map((o) => `<button class="opz ${scelte.includes(String(o.k)) ? 'scelta' : ''}" data-s="${esc(o.k)}">${tondo(Number(o.k), 'mini')}${esc(o.t)}</button>`).join('')}</div>`;
  }
  const pronto = scelte.length >= d.min && scelte.length <= d.max;
  const quante = d.max > 1 ? ` (${scelte.length} / ${d.max})` : '';
  const t = d.min === 0 && scelte.length === 0 ? 'NESSUNO' : (d.titolo === 'Il voto' ? 'CONFERMA IL VOTO' : 'CONFERMA' + quante);
  h += `<button class="grande ${d.titolo === 'Il voto' ? 'rosso' : ''}" id="conferma" ${pronto ? '' : 'disabled'}>${t}</button></div>`;
  return h;
}
function rispondi(d, c) {
  inviata = d.id;
  atto('r', vela(JSON.stringify({ q: d.id, c }), chiave()));
  suona('carta');
  scelte = [];
  partita();
}

// ------------------------------------------------------------------ fine partita
function fineHtml() {
  const e = S.esito || {};
  const vinto = (e.vincitori || []).includes(io);
  document.body.className = vinto ? 'fine-si' : 'fine-no';
  const SQ = { villaggio: 'il Villaggio', lupi: 'i Lupi Mannari', conciatore: 'il Conciatore', criceto: 'il Criceto Mannaro' };
  const tit = (e.squadre || []).length ? `Vinc${e.squadre.length > 1 || e.squadre[0] === 'lupi' ? 'ono' : 'e'} ${e.squadre.map((x) => SQ[x]).join(' e ')}` : 'Nessuno vince';
  const me = S.g[io] || {};
  let h = `<div class="box fine centro"><h2>${esc(tit)}</h2><p>${esc(e.motivo || '')}</p>${io >= 0 ? `<p class="${vinto ? 'oro' : 'tenue'}" style="font-size:22px">${vinto ? 'HAI VINTO!' : 'Hai perso.'} Eri ${esc(nomeR(me.rf))}.</p>` : ''}</div>`;
  h += `<div class="box fine"><div class="ruoli">${S.g.map((p) => { const m = p.morto || p.v === false; return `<div class="fr ${m ? 'morto' : ''}"><img src="${img(p.c)}" alt=""><span><b>${esc(p.n)}</b>${m ? ' <span class="male">morto</span>' : ''}<br><span class="${p.vince ? 'oro' : 'tenue'}">${esc(nomeR(p.rf))}</span></span></div>`; }).join('')}</div></div>`;
  const st = S.storia || [];
  const per = 4;
  const pagine = Math.max(1, Math.ceil(st.length / per));
  pagStoria = Math.min(pagStoria, pagine - 1);
  h += `<div class="box note"><h3>${classico() ? 'Cosa è successo' : 'Cosa è successo stanotte'}</h3>${st.slice(pagStoria * per, pagStoria * per + per).map((t) => `<div class="n"><span>${esc(t)}</span></div>`).join('')}
    ${pagine > 1 ? `<div class="pagine"><button class="piccolo" id="sp" ${pagStoria <= 0 ? 'disabled' : ''}>INDIETRO</button><span class="tenue">${pagStoria + 1} / ${pagine}</span><button class="piccolo" id="sn" ${pagStoria >= pagine - 1 ? 'disabled' : ''}>AVANTI</button></div>` : ''}</div>`;
  if (S.capo === slot) h += '<button class="grande verde" id="ancora">NUOVA PARTITA</button>';
  return h;
}

// ------------------------------------------------------------------ aiuto
function aiutoHtml() {
  const SEZ = [['tutorial', 'TUTORIAL'], ['regole', 'REGOLE'], ['ruoli', 'RUOLI'], ['notte', 'NOTTE']];
  let h = `<div class="sezioni">${SEZ.map(([k, t]) => `<button class="piccolo ${aiuto.sez === k ? 'si' : ''}" data-sez="${k}">${t}</button>`).join('')}</div>`;
  let corpo = '';
  let pagine = 1;
  if (!AI) return h + '<div class="box">Caricamento...</div>';
  const cl = classico() || S?.opz?.modo === 'classico';
  const reg = S?.regole || S?.opz?.regole || 'ultimate';
  const TUT = cl ? AI.tutorial_classico : AI.tutorial;
  const REG = cl ? AI.regole_classico[reg] : AI.regole;
  const RUOLI = cl ? RC[reg] : R;
  const ORD = cl ? NOTTE_C[reg] : NOTTE;
  if (aiuto.sez === 'tutorial') {
    pagine = TUT.length;
    const p = TUT[Math.min(aiuto.pag, pagine - 1)];
    corpo = `<div class="box aiuto"><div class="riga"><img class="cp" src="${img(p.carta)}" alt=""><h2>${esc(p.titolo)}</h2></div><p>${esc(p.testo)}</p></div>`;
  } else if (aiuto.sez === 'regole') {
    pagine = REG.length;
    const p = REG[Math.min(aiuto.pag, pagine - 1)];
    corpo = `<div class="box aiuto"><h2>${esc(p.titolo)}</h2>${p.punti.map((x) => `<p>- ${esc(x)}</p>`).join('')}</div>`;
  } else if (aiuto.sez === 'ruoli') {
    if (aiuto.sel) {
      const r = RUOLI[aiuto.sel] || Object.values(RUOLI)[0];
      corpo = `<div class="box aiuto"><div class="riga"><img class="cp" src="${img(r.id)}" alt=""><div><h2>${esc(r.nome)}</h2><span class="sq ${r.squadra}">${esc({ villaggio: 'Villaggio', lupi: 'Lupi Mannari', conciatore: 'Conciatore', criceto: 'Gioca da solo' }[r.squadra])}</span></div></div>
        <p>${esc(r.abilita)}</p><p class="tenue">${esc(r.consiglio)}</p>${!cl && AI.dettagli?.[r.id] ? `<p class="tenue piccola">${esc(AI.dettagli[r.id])}</p>` : ''}<button class="chiaro" id="indietro">TUTTI I RUOLI</button></div>`;
    } else {
      const l = Object.values(RUOLI);
      corpo = `<div class="griglia-r aiuto-r">${l.map((r) => `<button class="rc" data-info="${r.id}"><img src="${img(r.id)}" alt="">${esc(r.nome)}</button>`).join('')}</div>`;
    }
  } else {
    corpo = `<div class="box aiuto notte-l">${ORD.map((r, k) => `<div class="riga"><img src="${img(r)}" alt=""><span><b>${k + 1}. ${esc(RUOLI[r]?.nome || r)}</b></span></div>`).join('')}</div>`;
  }
  h += corpo;
  if (pagine > 1) h += `<div class="pagine"><button class="piccolo" id="ap" ${aiuto.pag <= 0 ? 'disabled' : ''}>INDIETRO</button><span class="tenue">${aiuto.pag + 1} / ${pagine}</span><button class="piccolo" id="an" ${aiuto.pag >= pagine - 1 ? 'disabled' : ''}>AVANTI</button></div>`;
  return h;
}
function collegaAiuto(root) {
  root.querySelectorAll('[data-sez]').forEach((b) => { b.onclick = () => { suona('tocca'); aiuto = { sez: b.dataset.sez, pag: 0, sel: '' }; disegna(); }; });
  root.querySelectorAll('[data-info]').forEach((b) => { b.onclick = () => { suona('tocca'); aiuto.sel = b.dataset.info; disegna(); }; });
  const ap = root.querySelector('#ap'); if (ap) ap.onclick = () => { aiuto.pag--; disegna(); };
  const an = root.querySelector('#an'); if (an) an.onclick = () => { aiuto.pag++; disegna(); };
  const ind = root.querySelector('#indietro'); if (ind) ind.onclick = () => { aiuto.sel = ''; disegna(); };
}

// ------------------------------------------------------------------ disegno
function partita() {
  const d = mio?.d && mio.d.id !== undefined && mio.d.id !== inviata ? mio.d : null;
  if (d && d.id !== domandaVista) {
    domandaVista = d.id;
    scelte = [];
    suona(d.titolo === 'Il voto' ? 'voto' : 'turno');
    vibra(d.titolo === 'Il voto' ? 200 : 160);
  }
  const notte = S.fase === 'notte' || S.fase === 'rivela';
  document.body.className = notte ? 'notte' : (S.fase === 'voto' ? 'voto' : (S.fase === 'giorno' ? 'giorno' : ''));
  let corpo = '';
  if (S.fase === 'fine') corpo = fineHtml();
  else if (d) corpo = domandaHtml(d);
  else if ((S.fase === 'notte' || S.fase === 'alba') && scheda !== 'aiuto') corpo = `<div class="box centro dormi"><img src="${img('_retro')}" alt=""><h2>Occhi chiusi...</h2><p>Il Narratore sta chiamando: <b class="oro">${esc(nomeR(S.passo) || '...')}</b>.</p><p class="tenue">Se tocca a te il telefono vibra.</p></div>`;
  else if (scheda === 'aiuto') corpo = aiutoHtml();
  else if (scheda === 'villaggio') corpo = villaggioHtml();
  else if (scheda === 'dichiara') corpo = dichiaraHtml();
  else corpo = ioHtml();
  let h = `${testata()}${S.fase !== 'fine' ? faseHtml() : ''}<div class="principale">${corpo}</div>`;
  if (S.fase !== 'fine' && !(d && d.tipo === 'visto')) {
    h += `<div class="piede"><button data-tab="io" class="${scheda === 'io' ? 'su' : ''}">IO</button>
      <button data-tab="villaggio" class="${scheda === 'villaggio' ? 'su' : ''}">VILLAGGIO</button>
      <button data-tab="dichiara" class="${scheda === 'dichiara' ? 'su' : ''}" ${S.fase === 'giorno' && !(classico() && mio?.vivo === false) ? '' : 'disabled'}>DICHIARA</button>
      <button data-tab="aiuto" class="${scheda === 'aiuto' ? 'su' : ''}">AIUTO</button></div>`;
  }
  app.innerHTML = h;
  collega(d);
}

function collega(d) {
  app.querySelectorAll('[data-s]').forEach((b) => {
    b.onclick = () => {
      const k = b.dataset.s;
      suona('tocca');
      if (d.max > 1) {
        if (scelte.includes(k)) scelte = scelte.filter((x) => x !== k);
        else if (scelte.length < d.max) scelte.push(k);
      } else scelte = scelte[0] === k && d.min === 0 ? [] : [k];
      partita();
    };
  });
  const conf = app.querySelector('#conferma');
  if (conf) conf.onclick = () => rispondi(d, scelte);
  const ok = app.querySelector('[data-ok]');
  if (ok) ok.onclick = () => rispondi(d, ['ok']);
  app.querySelectorAll('[data-tab]').forEach((b) => { b.onclick = () => { suona('tocca'); scheda = b.dataset.tab; passoD = null; partita(); }; });
  app.querySelectorAll('[data-tav]').forEach((b) => { b.onclick = () => { suona('tocca'); atto('tavolo', b.dataset.tav); }; });
  app.querySelectorAll('[data-accusa]').forEach((b) => {
    b.onclick = () => {
      if (b.dataset.conferma !== '1') { b.dataset.conferma = '1'; b.textContent = 'SICURO?'; suona('tocca'); return; }
      atto('a', vela(JSON.stringify({ a: 'accusa', b: Number(b.dataset.accusa) }), chiave()));
      suona('voto');
    };
  });
  const t = app.querySelector('#tocca-io'); if (t) t.onclick = () => { nascosto = !nascosto; partita(); };
  const np = app.querySelector('#np'); if (np) np.onclick = () => { pagNote--; partita(); };
  const nn = app.querySelector('#nn'); if (nn) nn.onclick = () => { pagNote++; partita(); };
  const sp = app.querySelector('#sp'); if (sp) sp.onclick = () => { pagStoria--; partita(); };
  const sn = app.querySelector('#sn'); if (sn) sn.onclick = () => { pagStoria++; partita(); };
  const an = app.querySelector('#ancora'); if (an) an.onclick = () => atto('ancora', '');
  collegaDichiara();
  collegaAiuto(app);
}

function disegna() {
  if (!S) { app.innerHTML = `${testata()}<div class="ingresso"><div class="box centro">Collegamento al tavolo...</div></div>`; return; }
  if (slot < 0) { if (!app.querySelector('#nome')) schermataNome(); return; }
  if (S.fase === 'sala') { sala(); return; }
  if (!S.g) return;
  io = S.g.findIndex((p) => p.s === slot && !p.b);
  if (io !== ascoltoSeg) {
    if (staccaSeg) { try { staccaSeg(); } catch (e) { /* ok */ } }
    segVelato = '';
    ascoltoSeg = io;
    if (io >= 0) staccaSeg = rete.on(`${RADICE}/${codice}/labels/${io}`, (v) => { segVelato = typeof v === 'string' ? v : ''; disegna(); });
  }
  mio = null;
  if (io >= 0 && segVelato) {
    try { mio = JSON.parse(svela(segVelato, chiave())); } catch (e) { mio = null; }
  }
  if (mio && mio.d && Object.keys(mio.d).length === 0) mio.d = null;
  if (S.fase !== ultimaFase) {
    if (S.fase === 'notte') { suona('notte'); scheda = 'io'; nascosto = true; }
    if (classico() && S.fase === 'giorno') pagNote = 0;
    if (S.fase === 'giorno') { suona('giorno'); scheda = 'io'; bozza = { r: '', info: [] }; }
    if (S.fase === 'rivela') { inviata = -1; domandaVista = -1; pagNote = 0; pagStoria = 0; nascosto = true; }
    if (S.fase === 'fine') suona('fine');
    ultimaFase = S.fase;
  }
  partita();
}

// ------------------------------------------------------------------ avvio
async function avvia() {
  try {
    const dati = await (await fetch('data/ruoli.json')).json();
    R = Object.fromEntries(dati.ruoli.map((r) => [r.id, r]));
    NOTTE = dati.notte;
    ART = Object.fromEntries(dati.artefatti.map((a) => [a.id, a]));
  } catch (e) { R = {}; }
  try {
    const c = await (await fetch('data/classico.json')).json();
    for (const k of Object.keys(c)) { RC[k] = Object.fromEntries(c[k].ruoli.map((r) => [r.id, r])); NOTTE_C[k] = c[k].notte; }
  } catch (e) { RC = {}; }
  try { AI = await (await fetch('data/aiuto.json')).json(); } catch (e) { AI = null; }
  if (codice.length !== 4) { schermataCodice(); return; }
  disegna();
  try {
    rete = creaRete();
    uid = await rete.init();
  } catch (e) {
    schermataCodice('Non riesco a collegarmi: controlla la connessione e riprova.');
    return;
  }
  const host = await rete.get(`${RADICE}/${codice}/host`).catch(() => null);
  if (!host) { codice = ''; schermataCodice('Stanza non trovata: controlla il codice sulla TV.'); return; }
  rete.on(`${RADICE}/${codice}/seats`, (v) => {
    posti = v || {};
    let trovato = -1;
    for (const k of Object.keys(posti)) if (posti[k]?.uid === uid) trovato = Number(k);
    if (trovato >= 0 && nome === '') nome = posti[trovato].name || '';
    if (trovato !== slot) { slot = trovato; disegna(); }
  });
  rete.on(`${RADICE}/${codice}/game`, (v) => {
    try { S = typeof v === 'string' ? JSON.parse(v) : null; } catch (e) { S = null; }
    if (!S) S = { fase: 'sala', g: [] };
    disegna();
  });
  document.addEventListener('pointerdown', sbloccaAudio, { once: true });
}
avvia();
