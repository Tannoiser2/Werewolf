# Regole classiche a più notti -> data/classico.json
# Due regolamenti: Ultimate Werewolf (Bézier, lo stesso editore di One Night) e Lupus in Tabula (dV Giochi).
# Ogni ruolo usa un'illustrazione delle carte del modulo ("a"); le carte di Lupus in Tabula hanno il loro nome.
import json, os

UW = [
 # id, nome, a (carta), squadra, dal numero di giocatori, abilità, consiglio
 ("werewolf", "Lupo Mannaro", "werewolf", "lupi", 0,
  "Ogni notte (dalla seconda) ti svegli con gli altri Lupi e scegliete insieme chi sbranare. La prima notte vi riconoscete soltanto.",
  "Di giorno fingi di essere un Paesano e difendi i compagni senza farti notare."),
 ("villager", "Paesano", "villager", "villaggio", 0,
  "Non hai poteri notturni: di giorno ragiona, accusa e vota.",
  "Le tue parole contano: fai domande e cerca le contraddizioni."),
 ("seer", "Veggente", "seer", "villaggio", 0,
  "Ogni notte scegli un giocatore e scopri se è un Lupo Mannaro.",
  "Rivelarti presto aiuta il villaggio ma ti rende il bersaglio dei Lupi: scegli il momento."),
 ("bodyguard", "Guardia del Corpo", "bodyguard", "villaggio", 0,
  "Ogni notte scegli un giocatore (non te stesso, mai lo stesso due notti di fila): se i Lupi lo attaccano, non muore.",
  "Proteggi chi si è rivelato Veggente."),
 ("witch", "Strega", "witch", "villaggio", 7,
  "Ogni notte scopri chi hanno attaccato i Lupi. Una volta per partita puoi salvarlo; una volta per partita puoi uccidere un giocatore.",
  "Il veleno è prezioso: usalo quando sei sicuro di avere trovato un Lupo."),
 ("hunter", "Cacciatore", "hunter", "villaggio", 7,
  "Quando muori (di notte o giustiziato) scegli subito un giocatore che muore con te.",
  "Se ti accusano, ricorda a tutti che porterai con te qualcuno."),
 ("mason", "Massone", "mason", "villaggio", 9,
  "La prima notte ti svegli con gli altri Massoni e vi riconoscete.",
  "Due Massoni che si confermano sono una base sicura per il villaggio."),
 ("cursed", "Maledetto", "cursed", "villaggio", 8,
  "Sei un Paesano, ma se i Lupi ti attaccano non muori: diventi un Lupo Mannaro e ti unisci a loro.",
  "Se una notte scopri di essere diventato Lupo, cambia gioco senza farti scoprire."),
 ("prince", "Principe", "prince", "villaggio", 9,
  "Se vieni giustiziato riveli la carta e sopravvivi (una volta).",
  "Puoi esporti con coraggio: la prima esecuzione non ti uccide."),
 ("apprentice_seer", "Apprendista Veggente", "apprentice_seer", "villaggio", 10,
  "Se la Veggente muore, diventi tu la Veggente dalla notte seguente.",
  "Resta nell'ombra finché la Veggente è viva."),
 ("aura_seer", "Veggente dell'Aura", "aura_seer", "villaggio", 10,
  "Ogni notte scegli un giocatore e scopri se ha un ruolo speciale (cioè se non è né Paesano né Lupo Mannaro).",
  "Trovare i ruoli speciali aiuta a capire chi dice la verità."),
 ("minion", "Servitore", "minion", "lupi", 11,
  "La prima notte scopri chi sono i Lupi (loro non sanno chi sei). Vinci con loro; per la Veggente sei un innocente.",
  "Attira i sospetti e confondi il villaggio."),
 ("village_idiot", "Scemo del Villaggio", "village_idiot", "villaggio", 11,
  "Sei un Paesano, ma voti sempre SÌ all'esecuzione: il tuo voto lo dà il Narratore.",
  "Puoi dire quello che vuoi: tanto voti sempre per giustiziare."),
 ("paranormal_investigator", "Investigatore del Paranormale", "paranormal_investigator", "villaggio", 12,
  "Una volta per partita, di notte, scegli un giocatore: scopri se lui o uno dei suoi due vicini è un Lupo Mannaro.",
  "Usalo quando i sospetti si concentrano in una zona del tavolo."),
 ("tanner", "Conciatore", "tanner", "conciatore", 12,
  "Vinci se muori (di notte o giustiziato). Gli altri continuano a giocare.",
  "Fatti sospettare, ma non troppo presto."),
]
UW_NOTTE = ["mason", "minion", "bodyguard", "werewolf", "witch", "seer", "aura_seer", "paranormal_investigator"]
UW_PRIORITA = ["seer", "bodyguard", "witch", "hunter", "mason", "cursed", "prince", "apprentice_seer", "aura_seer",
               "minion", "village_idiot", "paranormal_investigator", "tanner"]

LT = [
 ("lt_lupo", "Lupo Mannaro", "werewolf", "lupi", 0,
  "Dalla seconda notte ti svegli con gli altri Lupi e scegliete un Umano da sbranare. La prima notte vi riconoscete soltanto.",
  "Di giorno parla come un Villico e non difendere troppo i compagni."),
 ("lt_villico", "Villico", "villager", "villaggio", 0,
  "Un Umano senza poteri: parla, sospetta e vota.",
  "Fai domande e ricorda chi ha votato chi."),
 ("lt_veggente", "Veggente", "seer", "villaggio", 0,
  "Ogni notte indichi un giocatore e scopri se è un Lupo Mannaro. Se indichi il Criceto Mannaro, muore.",
  "Puoi dire di essere la Veggente, ma non mostrare mai la carta."),
 ("lt_medium", "Medium", "aura_seer", "villaggio", 9,
  "Dalla seconda notte scopri se l'ultimo giocatore linciato era un Lupo Mannaro.",
  "Le tue informazioni confermano o smentiscono la Veggente."),
 ("lt_indemoniato", "Indemoniato", "minion", "lupi", 10,
  "Sei un Umano che tifa per i Lupi, ma non sai chi sono: vinci se vincono loro. Per la Veggente sei umano.",
  "Proteggi chi sembra un Lupo e accusa chi sembra la Veggente."),
 ("lt_guardia", "Guardia del Corpo", "bodyguard", "villaggio", 11,
  "Dalla seconda notte proteggi un giocatore: se i Lupi lo scelgono, quella notte non muore nessuno.",
  "Proteggi la Veggente quando si è rivelata."),
 ("lt_gufo", "Gufo", "revealer", "villaggio", 12,
  "Ogni notte scegli un giocatore: il giorno dopo sarà per forza uno dei due sospettati del ballottaggio.",
  "Porta al ballottaggio chi non riesci a smascherare con le parole."),
 ("lt_massone", "Massone", "mason", "villaggio", 13,
  "La prima notte apri gli occhi con l'altro Massone e vi riconoscete.",
  "Insieme siete una coppia fidata per il villaggio."),
 ("lt_criceto", "Criceto Mannaro", "dream_wolf", "criceto", 15,
  "Giochi da solo: i Lupi non possono ucciderti, ma muori se la Veggente ti indica. Se sei vivo a fine partita vinci solo tu.",
  "Sopravvivi: fatti linciare il meno possibile e stai lontano dalla Veggente."),
 ("lt_mitomane", "Mitomane", "doppelganger", "villaggio", 16,
  "Alla fine della seconda notte indichi un giocatore: se è un Lupo diventi Lupo, se è la Veggente diventi Veggente, altrimenti resti Umano.",
  "Scegli bene: puoi cambiare squadra."),
]
LT_NOTTE = ["lt_massone", "lt_guardia", "lt_lupo", "lt_veggente", "lt_medium", "lt_gufo", "lt_mitomane"]
LT_PRIORITA = ["lt_veggente", "lt_medium", "lt_indemoniato", "lt_guardia", "lt_gufo", "lt_massone", "lt_criceto", "lt_mitomane"]

def ruoli(l):
    return [{"id": i, "nome": n, "a": a, "squadra": s, "min": m, "abilita": ab, "consiglio": k} for i, n, a, s, m, ab, k in l]

def mazzi_uw():
    out = {}
    for n in range(5, 16):
        lupi = 1 if n <= 8 else (2 if n <= 11 else 3)
        m = ["werewolf"] * lupi
        speciali = []
        for r in UW_PRIORITA:
            req = next(x[4] for x in UW if x[0] == r)
            if n >= req:
                speciali += ["mason", "mason"] if r == "mason" else [r]
        posto = n - lupi - max(2, round(n * 0.4))
        m += speciali[:posto]
        while len(m) < n:
            m.append("villager")
        out[str(n)] = m
    return out

def mazzi_lt():
    out = {}
    for n in range(6, 17):
        lupi = 1 if n <= 6 else (2 if n <= 15 else 3)
        m = ["lt_lupo"] * lupi + ["lt_veggente"]
        for r in LT_PRIORITA[1:]:
            req = next(x[4] for x in LT if x[0] == r)
            if n >= req:
                m += ["lt_massone", "lt_massone"] if r == "lt_massone" else [r]
        while len(m) < n:
            m.append("lt_villico")
        out[str(n)] = m[:n]
    return out

D = {
 "ultimate": {"nome": "Ultimate Werewolf", "ruoli": ruoli(UW), "notte": UW_NOTTE, "mazzi": mazzi_uw(), "min": 5, "max": 15},
 "lupus": {"nome": "Lupus in Tabula", "ruoli": ruoli(LT), "notte": LT_NOTTE, "mazzi": mazzi_lt(), "min": 6, "max": 16},
}
json.dump(D, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data', 'classico.json'), 'w'), ensure_ascii=False, indent=1)
for k, v in D.items():
    print(k, {n: len(m) for n, m in v["mazzi"].items()})
    print(v["mazzi"]["8"], v["mazzi"]["12"])
