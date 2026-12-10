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

# ------------------------------------------------------------------ versione classica a più notti
TUTORIAL_CLASSICO = [
 ("werewolf", "Il classico a più notti",
  "Nella versione classica si gioca come nel Lupus in Tabula di una volta: ogni notte i Lupi Mannari sbranano qualcuno, ogni giorno il villaggio discute e manda a morte un sospettato. "
  "Chi muore è fuori dalla partita (in Lupus in Tabula diventa un fantasma che non parla). Si va avanti finché i Lupi sono tutti morti, e vince il Villaggio, o finché i Lupi sono tanti quanti gli altri, e vincono loro."),
 ("seer", "La TV, i telefoni e il Narratore",
  "Il Narratore è il computer: di notte chiama i ruoli uno alla volta (anche quelli già morti, per non tradirli) e i telefoni di chi deve agire vibrano. "
  "La TV mostra il villaggio: chi è vivo, chi è morto, cosa ha detto ciascuno, i voti. Nella sala scegli il regolamento: Ultimate Werewolf oppure Lupus in Tabula."),
 ("bodyguard", "La notte",
  "La prima notte i Lupi si riconoscono soltanto (e i Massoni, il Servitore). Dalla seconda notte scelgono una vittima: se sono in più, vince la scelta più votata dal branco. "
  "La Guardia del Corpo protegge, la Veggente controlla, la Strega può salvare o avvelenare. All'alba il Narratore annuncia chi è morto."),
 ("hunter", "Il giorno con Ultimate Werewolf",
  "Si discute a voce. Dalla scheda VILLAGGIO del telefono puoi accusare un giocatore: tutti i vivi votano subito SÌ o NO. Se i SÌ sono più della metà dei vivi, l'accusato viene giustiziato e la sua carta si scopre; il giorno finisce. "
  "Ognuno può accusare una volta al giorno e ognuno può essere accusato una volta. Se nessuno viene giustiziato prima della fine del tempo, cala la notte."),
 ("lt_veggente", "Il giorno con Lupus in Tabula",
  "Si discute a voce. Alla fine del tempo tutti, anche i fantasmi, indicano sul telefono il loro sospettato: i due più votati (più quello scelto dal Gufo) vanno al ballottaggio. "
  "Possono difendersi, poi votano i vivi che non sono sospettati: chi prende più voti viene linciato. In Lupus in Tabula le carte dei morti non si scoprono: il Medium ti dirà se il linciato era un Lupo."),
 ("villager", "Dichiarare e accusare",
  "Nella scheda DICHIARA del telefono puoi dire chi sei e cosa hai scoperto (\"Ho controllato Marco: è un Lupo!\", \"Stanotte ho protetto Anna\", \"Sospetto di Luca\"). Puoi mentire: i Lupi lo fanno. "
  "La dichiarazione compare in grande sulla TV e il Narratore la legge; i giocatori finti ne tengono conto, e ricordano anche come ha votato ciascuno."),
]
REGOLE_CLASSICO = {
 "ultimate": [
  ("Lo scopo", ["Villaggio: eliminare tutti i Lupi Mannari.", "Lupi Mannari: diventare tanti quanti gli altri giocatori vivi.", "Conciatore: farsi uccidere (gli altri continuano)."]),
  ("La notte", ["La prima notte i Lupi si riconoscono e non cacciano.", "Dalla seconda notte il branco sceglie una vittima (vince la scelta più votata).", "Ordine: Massoni e Servitore (solo la prima notte), Guardia del Corpo, Lupi, Strega, Veggente, Veggente dell'Aura, Investigatore."]),
  ("Il giorno", ["Si discute; chiunque può accusare un giocatore dal telefono.", "Votano tutti i vivi: servono più della metà dei vivi per giustiziare.", "Una sola esecuzione al giorno; la carta del giustiziato si scopre."]),
  ("I morti", ["Chi muore scopre la carta e non parla più.", "Il Cacciatore che muore spara a un giocatore.", "Se muore la Veggente, l'Apprendista diventa Veggente."]),
  ("Ruoli speciali", ["Maledetto: se i Lupi lo attaccano diventa Lupo invece di morire.", "Principe: la prima esecuzione non lo uccide.", "Scemo del Villaggio: vota sempre SÌ."]),
  ("Bilanciamento", ["Un Lupo fino a 8 giocatori, due fino a 11, tre da 12.", "Il mazzo consigliato aggiunge i ruoli speciali secondo il numero di giocatori.", "Con SCELTO DA VOI tocchi le carte sulla TV per comporre il mazzo."]),
 ],
 "lupus": [
  ("Lo scopo", ["Umani: linciare tutti i Lupi Mannari.", "Lupi Mannari: diventare tanti quanti gli Umani vivi.", "Criceto Mannaro: se è vivo a fine partita vince solo lui. L'Indemoniato vince con i Lupi."]),
  ("La notte", ["La prima notte i Lupi e i Massoni si riconoscono; non muore nessuno.", "Ogni notte: Guardia del Corpo (dalla seconda), Lupi, Veggente, Medium (dalla seconda), Gufo; il Mitomane alla fine della seconda notte.", "Il Narratore chiama le fasi anche se quel personaggio è morto."]),
  ("Il giorno", ["Si discute per qualche minuto (non si mostrano le carte).", "Tutti, anche i fantasmi, votano un sospettato: i due più votati vanno al ballottaggio (il Gufo ne impone uno).", "Al ballottaggio votano i vivi non sospettati: il più votato viene linciato (a parità decide il caso)."]),
  ("I fantasmi", ["Chi muore diventa un fantasma: non parla, non rivela la carta, non ha poteri.", "I fantasmi votano i sospettati ma non al ballottaggio.", "Il Medium scopre se l'ultimo linciato era un Lupo."]),
  ("Personaggi", ["Criceto Mannaro: i Lupi non possono ucciderlo; muore se la Veggente lo indica.", "Gufo: sceglie di notte chi sarà per forza sospettato.", "Mitomane: diventa Lupo o Veggente se indica uno di loro."]),
  ("Numero di giocatori", ["8 giocatori: 2 Lupi, la Veggente e 5 Villici; dal 9 si aggiungono Medium, Indemoniato, Guardia, Gufo, Massoni, Criceto, Mitomane.", "Da 16 giocatori i Lupi sono 3.", "Si può giocare anche in 6 o 7 con un Lupo solo (variante)."]),
 ],
}

out = {'tutorial': [{'carta': c, 'titolo': t, 'testo': x} for c, t, x in TUTORIAL],
       'regole': [{'titolo': t, 'punti': l} for t, l in REGOLE], 'dettagli': DETTAGLI,
       'tutorial_classico': [{'carta': c, 'titolo': t, 'testo': x} for c, t, x in TUTORIAL_CLASSICO],
       'regole_classico': {k: [{'titolo': t, 'punti': l} for t, l in v] for k, v in REGOLE_CLASSICO.items()}}
json.dump(out, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data', 'aiuto.json'), 'w'), ensure_ascii=False, indent=1)
print('aiuto pronto')
