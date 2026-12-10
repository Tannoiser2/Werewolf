# Lupi Mannari per una Notte

Versione digitale di **One Night Ultimate Werewolf** con l'espansione **Daybreak** e i tre ruoli del Bonus Pack 1
(Veggente dell'Aura, Principe, Maledetto), tutto in italiano con le carte originali.

- **La TV** (o l'iPad collegato alla TV) è il villaggio: carte coperte dei giocatori, le carte al centro, il Narratore
  che parla in italiano, il diario e, a fine partita, cosa è successo davvero durante la notte.
- **I telefoni** entrano con il QR code e un selfie: ognuno guarda in segreto la sua carta, fa le azioni della notte,
  dichiara di giorno (anche mentendo) e vota.
- **Giocatori finti** per i posti vuoti: di notte agiscono, di giorno dichiarano (i Lupi bluffano, il Conciatore si fa
  notare) e votano tenendo conto di ciò che sanno e di ciò che hanno sentito.
- Mazzi pronti (Classico, Daybreak, Misto) o scelti toccando le carte sulla TV, da 3 a 10 giocatori.
- Tutorial, regole, ruoli, ordine della notte e artefatti sia sulla TV sia sul telefono.

## Versione classica a più notti

Nella sala si sceglie anche il gioco classico, con il Narratore che chiama i ruoli notte dopo notte:

- **Ultimate Werewolf** (5-15 giocatori): dal telefono si accusa un giocatore e tutti i vivi votano SÌ o NO; servono
  più della metà dei vivi. Guardia del Corpo, Strega, Veggente, Veggente dell'Aura, Investigatore, Cacciatore,
  Apprendista, Massoni, Servitore, Maledetto, Principe, Scemo del Villaggio, Conciatore.
- **Lupus in Tabula** (6-16 giocatori): a fine giorno tutti (anche i fantasmi) votano i sospettati, poi i vivi non
  sospettati votano al ballottaggio. Veggente, Medium, Indemoniato, Guardia, Gufo, Massoni, Criceto Mannaro, Mitomane.

Motore in `scripts/classico.gd`, giocatori finti in `scripts/ia_classico.gd`, dati in `data/classico.json`
(generato da `tools/classico.py`).

## Struttura

- `scripts/motore.gd` – il Narratore: notte nell'ordine ufficiale, scambi di carte, voto, vittorie.
- `scripts/ia.gd` – i giocatori finti.
- `scripts/main.gd`, `scripts/vista.gd` – il tavolo sulla TV (Godot 4.7, web).
- `web/` – la pagina dei telefoni (HTML/JS) e il ponte con Firebase (radice `werewolf`).
- `tools/ruoli.py`, `tools/aiuto.py` – testi italiani dei ruoli e dell'aiuto (`data/*.json`).
- `tools/prepara_carte.py` – carte del modulo TTS con il nome in italiano.

## Prove

```
godot --headless --path . --script tests/sim.gd              # partite automatiche (PARTITE, MAZZO, GIOCATORI)
tools/costruisci_web.sh && node tests/browser.mjs build/web /tmp/prova classico 4 3 100
```

Pubblicazione: commit con `[pubblica]` nel messaggio (o Actions › Pubblica › Run workflow).

## La piazza animata (3D o 2D)

Nella sala, **PIAZZA 3D** sostituisce sulla TV il tavolo di carte con la piazza del villaggio: fondali dipinti che
cambiano con la fase (notte, alba, giorno, tramonto per il voto, festa o luna rossa alla fine) e i personaggi in 3D.
Durante la partita ognuno è un Villico finché non dichiara un ruolo; i morti cadono a terra; nel voto si alzano le mani.
A fine partita **RIVEDI LA PARTITA** fa rifare l'intera storia ai personaggi veri, senza interruzioni.

- Modelli: i 12 ruoli del gioco base fatti con Meshy da immagini in T-pose, ridotti a 20 mila triangoli, con lo
  scheletro di Mixamo (`assets/3d/*.glb`); le animazioni stanno tutte in `assets/3d/animazioni.glb` e valgono per tutti.
- Gli altri ruoli usano il modello più simile (`Piazza3D.SIMILI`) o il Villico.
- Modelli e fondali non sono nel pacchetto del gioco: si scaricano solo quando si accende la piazza.
- I motori registrano in `S["film"]` gli eventi della partita (chi guarda, ruba, scambia, attacca, vota, muore) per il replay.
- Nella sala il bottone PIAZZA ANIMATA passa da NO a 3D a 2D: la versione 2D usa le illustrazioni intere
  (`assets/2d/*.webp`, tutti i 26 ruoli) come figure di carta sulla stessa piazza, con le stesse scene e lo stesso replay.
- `?piazza3d` / `?piazza2d` mostrano la prova a ciclo; `?tred` o `?due_d` accendono la piazza dalla sala.
