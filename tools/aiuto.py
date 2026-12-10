# Tutorial, regole e dettagli dei ruoli -> data/aiuto.json (li leggono la TV e i telefoni)
import json, os

TUTORIAL = [
 ("_retro", "Una notte sola",
  "Lupi Mannari per una Notte è un gioco di bluff velocissimo: una sola notte, un solo giorno, un solo voto. "
  "Ognuno riceve una carta segreta; tre carte restano al centro del tavolo. Di notte alcuni ruoli guardano o scambiano le carte, "
  "di giorno si discute e alla fine si vota tutti insieme. Se muore un Lupo Mannaro vince il Villaggio; se nessun Lupo muore vincono i Lupi."),
 ("seer", "La TV e i telefoni",
  "La TV mostra il villaggio: le carte coperte dei giocatori, le tre carte al centro, il Narratore e il diario. "
  "Ognuno gioca con il proprio telefono: inquadra il QR code (o apri la pagina del telefono e scrivi il codice di 4 lettere), scrivi il tuo nome e fatti un selfie: "
  "la tua faccia comparirà sull'angolo della tua carta. Il primo che entra è il capotavola e sceglie il mazzo, i giocatori finti e la durata della discussione."),
 ("robber", "La tua carta",
  "All'inizio il telefono ti mostra la tua carta: guardala coprendo lo schermo e tocca HO VISTO. "
  "Attenzione: di notte qualcuno potrebbe scambiarla. Alla fine conta la carta che hai davanti dopo la notte, non quella iniziale. "
  "Il Ladro, il Combinaguai, la Strega, l'Ubriacone, il Lupo Alfa e lo Scemo del Villaggio spostano le carte."),
 ("werewolf", "La notte",
  "Il Narratore chiama i ruoli uno alla volta, nell'ordine stampato in AIUTO › LA NOTTE. Quando tocca al tuo ruolo il telefono vibra e ti fa una domanda: "
  "scegli tocca e conferma. Ti svegli secondo la carta che hai ricevuto all'inizio, anche se nel frattempo te l'hanno cambiata. "
  "Il Narratore chiama anche i ruoli che sono al centro e aspetta lo stesso tempo: così nessuno capisce dove sono le carte."),
 ("troublemaker", "Il giorno",
  "All'alba si discute a voce. Nella scheda DICHIARA del telefono puoi dire che ruolo sei e cosa hai fatto o visto (\"Ho visto la carta di Marco: era il Ladro\", \"Ho scambiato Anna e Luca\"). "
  "La dichiarazione compare in grande sulla TV e la legge il Narratore. Puoi mentire: i Lupi lo fanno sempre. I giocatori finti ascoltano le dichiarazioni e ne tengono conto quando votano."),
 ("hunter", "Il voto",
  "Quando il tempo finisce (o il tavolo tocca VOTIAMO ORA) ognuno vota sul telefono chi uccidere. Muore chi prende più voti, purché siano almeno 2; "
  "in caso di pareggio muoiono tutti i più votati; se tutti prendono un voto solo non muore nessuno. "
  "Il Cacciatore che muore porta con sé chi ha votato; la Guardia del Corpo protegge chi vota; il Principe non può essere ucciso dai voti."),
 ("tanner", "Chi vince",
  "Si girano tutte le carte. Vince il Villaggio se muore almeno un Lupo. Vincono i Lupi (e il Servitore) se c'è almeno un Lupo tra i giocatori e nessun Lupo muore. "
  "Il Conciatore vince solo se muore lui, e in quel caso i Lupi non vincono. Se tra i giocatori non c'è nessun Lupo, il Villaggio vince se non muore nessuno. "
  "Sulla TV la colonna di destra racconta cosa è successo davvero stanotte."),
 ("doppelganger", "Consigli",
  "Parla! Chi tace sembra un Lupo. Ricorda che la carta che hai visto all'inizio forse non è più tua: se sei Buono e qualcuno dice di averti scambiato, credigli. "
  "I Lupi di solito fingono di essere un Paesano o un ruolo che sanno essere al centro. Due persone che dicono lo stesso ruolo unico: almeno una mente."),
]

REGOLE = [
 ("Lo scopo", [
  "Villaggio: uccidere almeno un Lupo Mannaro.",
  "Lupi Mannari: arrivare al voto senza che muoia un Lupo.",
  "Conciatore: farsi uccidere.",
  "Il Servitore vince con i Lupi anche se muore lui."]),
 ("Le carte", [
  "Si gioca da 3 a 10 giocatori con una carta a testa più 3 carte al centro.",
  "Tutti sanno quali ruoli sono nel mazzo (colonna Ruoli in gioco), ma non chi li ha né quali sono al centro.",
  "Con il Lupo Alfa c'è una quarta carta al centro: un Lupo Mannaro in più che l'Alfa dà a un giocatore."]),
 ("La notte", [
  "I ruoli si svegliano in ordine (vedi LA NOTTE). Ci si sveglia con la carta ricevuta all'inizio.",
  "Le azioni si fanno sul telefono. Chi non risponde in tempo salta l'azione o il Narratore sceglie per lui.",
  "Lo scudo della Sentinella impedisce di guardare o spostare quella carta per tutta la notte."]),
 ("Il giorno", [
  "Si discute a voce; dal telefono si dichiarano ruolo e informazioni (si può mentire).",
  "Il tempo si vede sulla TV; il tavolo può aggiungere un minuto, mettere in pausa o votare subito.",
  "Le carte non si possono guardare di giorno: conta solo quello che si dice."]),
 ("Il voto", [
  "Tutti votano contemporaneamente sul telefono (non si può votare se stessi).",
  "Muore chi ha più voti, con almeno 2 voti; i pareggi uccidono tutti i più votati.",
  "Cacciatore, Guardia del Corpo, Principe e Maledetto cambiano il risultato (vedi i ruoli)."]),
 ("Chi vince", [
  "Se c'è almeno un Lupo tra i giocatori: vince il Villaggio se muore un Lupo, altrimenti vincono i Lupi.",
  "Se muore il Conciatore vince lui; i Lupi non vincono anche se nessun Lupo è morto.",
  "Se nessun giocatore è Lupo: vince il Villaggio se non muore nessuno. Il Servitore in quel caso vince se muore qualcun altro."]),
]

DETTAGLI = {
 "doppelganger": "Copia il ruolo e la squadra della carta che guarda. Se il ruolo copiato agisce di notte (Sentinella, Veggente, Ladro, Combinaguai, Strega, Scemo, Lupo Alfa, Lupo Mistico...) lo fa subito; se ha copiato un Lupo, il Servitore o un Massone si sveglia con loro; se ha copiato Insonne, Rivelatore o Curatore si sveglia subito dopo di loro. Il Doppelgänger-Sentinella ha un suo scudo.",
 "werewolf": "I Lupi si vedono a vicenda e vedono anche il Lupo Sognatore. Il Lupo solitario (unico Lupo tra i giocatori) può guardare una carta al centro.",
 "alpha_wolf": "Lo scambio è obbligatorio e non può colpire un altro Lupo. La carta Lupo in più sta accanto al centro: chi può guardare o prendere carte del centro (Veggente, Apprendista, Strega, Ubriacone, Lupo solitario) può scegliere anche lei.",
 "minion": "Se tra i giocatori non c'è nessun Lupo, il Servitore vince se muore qualcun altro.",
 "mason": "Le due carte Massone sono sempre insieme nel mazzo.",
 "robber": "Il Ladro non fa l'azione della carta rubata: diventa solo quel ruolo (e quella squadra).",
 "troublemaker": "I due giocatori scambiati non lo sanno: diventano l'uno il ruolo dell'altro.",
 "drunk": "Se la carta presa al centro è un Lupo, l'Ubriacone ora è un Lupo e non lo sa.",
 "insomniac": "Se lo scudo è sulla sua carta, l'Insonne non può guardarla.",
 "paranormal_investigator": "Se vede un Lupo (di qualsiasi tipo) o il Conciatore si ferma e passa a quella squadra. Un Doppelgänger che ha copiato un Lupo non lo fa cambiare.",
 "revealer": "La carta scoperta resta visibile sulla TV per tutto il giorno. Un Doppelgänger o un Investigatore scoperti restano a faccia in su.",
 "curator": "L'artefatto è scelto a caso e il Curatore non lo vede. Si può mettere anche sulla propria carta, mai su una carta con lo scudo o che ha già un artefatto. Gli artefatti che cambiano ruolo tolgono anche i poteri del Cacciatore e la vittoria del Conciatore.",
 "bodyguard": "Se il protetto ha più voti di tutti, muore chi ne ha di più dopo di lui (con almeno 2 voti).",
 "prince": "Funziona come la Guardia del Corpo, ma protegge sempre il Principe stesso.",
 "cursed": "Basta il voto di un solo Lupo: a quel punto il Maledetto conta come Lupo per la vittoria.",
 "hunter": "Il Cacciatore uccide chi ha votato anche se quello aveva pochi voti.",
 "tanner": "Se muore il Conciatore e anche un Lupo, vincono sia il Conciatore sia il Villaggio.",
 "village_idiot": "La sua carta e quella con lo scudo restano ferme; le altre girano di un posto.",
 "witch": "Se guarda una carta al centro deve per forza scambiarla con quella di un giocatore (anche la propria).",
 "aura_seer": "Vede chi ha guardato o spostato una carta prima di lei: Doppelgänger, Lupo solitario, Lupi Mistico e Alfa, Veggenti, Investigatore, Ladro, Strega, Combinaguai, Scemo del Villaggio.",
 "sentinel": "Lo scudo non si può mettere sulla propria carta. La carta con lo scudo non si guarda e non si sposta, nemmeno dal suo padrone (Ladro, Ubriacone, Strega, Insonne), e non riceve artefatti.",
 "dream_wolf": "Non si sveglia: non sa chi sono gli altri Lupi. Il Servitore lo vede.",
}

out = {'tutorial': [{'carta': c, 'titolo': t, 'testo': x} for c, t, x in TUTORIAL],
       'regole': [{'titolo': t, 'punti': l} for t, l in REGOLE], 'dettagli': DETTAGLI}
json.dump(out, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data', 'aiuto.json'), 'w'), ensure_ascii=False, indent=1)
print('aiuto pronto')
