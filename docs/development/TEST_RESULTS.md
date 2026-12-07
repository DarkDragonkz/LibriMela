# Risultati dei test — LibriMela 4.0

## Baseline (main @ ed94d5c, 3.4.2, prima delle modifiche)

- `tools/test_librimela.lua` (LuaJIT 2.1 via lupa): **279 passati, 0 falliti**.

## Milestone A (4.0.0-alpha.1)

### Automatici (Windows, lupa/LuaJIT 2.1)

| Suite | Risultato |
|---|---|
| `python -I tools/run_tests.py <lupa> src/koreader/plugins/librimela.koplugin` | 279/279 |
| `… test_standalone.lua` (router, guardia, streak, hook icona casa, updater semver) | 51/51 |
| `python -I tools/luacheck_syntax.py <lupa> src/koreader/plugins/librimela.koplugin` | 25 file, 0 errori |

### Emulatore KOReader (WSL, commit b32d91a = stesso del Kindle; 1272×1696, 300 dpi, colori)

Profilo: copia della copia del Kindle (`~/koreader-dev/kindle_us_lm4a`, SimpleUI
disattivato, Tascabile attivo). Screenshot reali in `screenshots/` (ridotti al 50%).

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| 1 | Avvio in modalità standalone → Home con dati reali (Dune 25%, 2 giorni di fila) | OK | 01 |
| 2 | Tocco su Dune → lettore alla posizione salvata | OK | 02 |
| 3 | Due pagine avanti, controlli al centro | OK | 03 |
| 4 | ✕ → ritorno alla Home; sidecar `percent_finished` = 0.24637 (1764/7160) | OK | 04 |
| 5 | Libreria → FileManager nativo (Cover Browser) | OK | 05 |
| 6 | Icona casa del FileManager → Home | OK | — |
| 7 | Altro → finestra azioni; Impostazioni di KOReader sopra la Home | OK | 07, 08 |
| 8 | Esplora → Tascabile sopra la Home | OK | 09 |
| 9 | Capitolo di Tascabile (rete) → lettore → ✕ → Home | OK (torna alla Home, non a Tascabile) | 12 |
| 10 | Copertine mancanti indicizzate in background, Home ridisegnata | OK | 14 |
| 11 | Guardia d'avvio (`home_boot_pending`) → libreria nativa, flag cancellato | OK | 13 |
| 12 | Altro → Torna all'interfaccia nativa → icona casa di nuovo nativa, `ui_mode = "native"` | OK | 15 |
| 13 | Avvio diretto nella Home in modalità notte | OK | 16 |
| — | Errori Lua nel registro durante tutte le prove | nessuno | — |

## B1 — Libreria (4.0.0-alpha.2)

Automatici: 279/279 · `test_standalone.lua` 66/66 (scansione con .sdr/nascosti/limite,
filtri, ordini, ritorno alla Libreria, una schermata alla volta) · sintassi 27 file.

Emulatore (stesso profilo, 15 libri: Dune + 4 di prova + 10 copie in `Books/Prova`):

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| B1 | Home → Libreria: 15 titoli, griglia 4×2, «Pagina 1 di 2» | OK | 20 |
| B2 | Freccia › → pagina 2 | OK | 21 |
| B3 | Filtro Fumetti → 1 titolo; copertina indicizzata in background | OK | 22 |
| B4 | Ordina: Recenti → Titolo | OK | — |
| B5 | Fumetto aperto dalla Libreria → ✕ → Libreria con filtro e ordine, 17% | OK | 25 |
| B6 | Libreria → Home: il fumetto è primo in «Continua a leggere» | OK | 26 |
| — | Errori Lua nel registro | nessuno | — |

## B2 — Stato e ricerca (4.0.0-alpha.3)

Automatici: 279/279 · `test_standalone.lua` 79/79 (stato con ripiego sul sidecar,
ricerca a più parole senza accenti/maiuscole, combinazione con i filtri, scheda Cerca
da Home e da Libreria, reset dello stato) · sintassi 27 file.

Emulatore (stesso profilo, 15 libri):

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| B2.1 | Libreria con la seconda riga di chip: ancora 4×2 (copertine ridotte ~5 %) | OK (prima della correzione: 1 riga) | 30 |
| B2.2 | Da leggere → 13 di 15 · In lettura → 2 di 15 (Fumetto 17 %, Dune 25 %) | OK | 31 |
| B2.3 | Chip Cerca → dialogo «Cerca nella Libreria» con tastiera, «romeo» → 1 risultato | OK | 32 |
| B2.4 | Scheda Cerca dalla Home → Libreria + dialogo; «leaves of grass» → 11 risultati, query nel titolo | OK | 33 |
| B2.5 | Chip ✕ → 15 titoli, ricerca annullata | OK | — |
| B2.6 | «zzz» → «Nessun risultato per «zzz».» | OK | 35 |
| B2.7 | In lettura + «dune» → 1 risultato | OK | 34 |
| B2.8 | Dune aperto dal risultato → ✕ → Libreria con stato e ricerca intatti; sidecar scritto | OK (registro) | — |
| — | Errori Lua nel registro | nessuno | — |

Correzioni nate dalle prove: griglia adattiva (B2.1); il chip con la query si
sovrapponeva a «Terminati» → query mostrata accanto al titolo, chip ridotto a ✕.

## B3 — Scaffale della Home (4.0.0-alpha.4)

Automatici: 279/279 · `test_standalone.lua` 91/91 (ordine per data con pareggi per titolo,
solo mai aperti, esclusione dei capitoli di Tascabile, limite n, cache della scansione con
età 0/300 s e cartella diversa, Tascabile assente o in errore) · sintassi 27 file.
Un test ha trovato un errore vero: con età 0 la cache veniva riusata nello stesso secondo.

Emulatore:

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| B3.1 | Home all'avvio: scaffale «Recenti» attivo, etichette Da leggere · Aggiunti in grigio | OK | 40 |
| B3.2 | Tocco «Da leggere» → libri mai aperti, più nuovi prima | OK | 41 |
| B3.3 | Tocco «Aggiunti» → ultimi arrivati con percentuale se iniziati | OK | 42 |
| B3.4 | Romeo aperto da «Da leggere» → ✕ → in «Continua a leggere», fuori da «Da leggere», vista mantenuta | OK | 43 |
| B3.5 | Capitolo finto in `Books/Tascabile/…` (il più recente): la Libreria lo mostra (16 titoli), «Aggiunti» no | OK (file poi tolto dal profilo) | 44 |
| B3.6 | Errori Lua nel registro | nessuno | — |

## C1+C2 — Content Provider API e Tascabile (4.0.0-alpha.5)

Automatici LibriMela: 279/279 · `test_standalone.lua` 126/126 (registro: validazione,
cache, `changed`, ascoltatori, `owns`, azioni filtrate, errori del fornitore isolati,
etichetta della ricerca online anche con `%`; liste: percorso codificato, voce in
Libreria al posto dei capitoli, ricerca su `search_text`, filtro Fumetti, ordine Recenti
con `recent_time`, Da leggere con `unread`, cronologia senza capitoli, ripiego D14).
Automatici Tascabile (ramo): 169 superati; 2 falliti già noti con lupa su Windows
(`test_downloads`, rinomina), non toccati. Due test nuovi hanno trovato un errore vero
(`ipairs` con il primo ospite `nil`).

Emulatore (copia del Kindle: 3 serie in libreria, capitoli letti online in cronologia):

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| C.1 | Home → Recenti: Berserk ×2 e One Piece come voci con «Cap. N · x%», niente file a codice | OK (prima di D17: file a codice visibili) | 50 |
| C.2 | Libreria → Fumetti: 4 di 18 (1 CBZ + 3 serie) con copertine dalla cache di Tascabile | OK | 51 |
| C.3 | Tocco su One Piece → scheda della serie di Tascabile sopra la Home | OK | 52 |
| C.4 | Indietro → Home; didascalia aggiornata da sola («1 nuovo · Cap. 180…») | OK | 56 |
| C.5 | Pressione lunga → Riprendi · Cap. 180 · 25% / Apri la scheda / Mostra le novità (1) | OK | 53 |
| C.6 | Cerca: riga «Cerca nelle fonti di Tascabile»; «berserk» → 2 risultati | OK (riga non toccata: rete) | 54, 55 |
| C.7 | Errori Lua nel registro | nessuno | — |

Non provati (richiedono la rete): «Riprendi» con lettura e ritorno; ricerca online.

## B2-bis — Elenco e ordine per autore (4.0.0-alpha.6)

Automatici: 279/279 · `test_standalone.lua` 128/128 (ordine per autore senza accenti né
maiuscole, senza autore in fondo, autore chiesto una volta per voce) · sintassi 28 file.

Emulatore (copia del Kindle, 18 titoli con 3 serie di Tascabile):

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| D.1 | Chip «Ordina» → menu: Recenti ✓ · Titolo · Autore · Aggiunti · Vista a griglia ✓ · Vista a elenco | OK | 60 |
| D.2 | Vista a elenco: 5 righe con copertina, titolo, autore, tipo · % o capitolo della serie | OK | 61 |
| D.3 | Ordine per autore: Herbert (F), LibriMela, MIURA ×2, ODA… | OK | 62 |
| D.4 | Dune aperto dall'elenco → ✕ → elenco per autore, stessa pagina | OK (registro) | 63 |
| — | Errori Lua nel registro | nessuno | — |

### Non ancora provato

- Kindle Colorsoft reale (da fare: installazione dello ZIP, punti 1–10 dei criteri).
- Risoluzione Paperwhite, bottone «Nei file (KOReader)» del dialogo Cerca, Cronologia/Raccolte dalla Home,
  libreria vuota (nessuna cronologia), assenza di Tascabile (barra a 4 schede: coperta
  solo dal codice e dal test di `Home.tabs`).

## D1 — Reading Insights (4.0.0-alpha.7)

Automatici: 279/279 · `test_standalone.lua` 147/147 (aggregazione per giorno con fixture
del 5/12/2026: oggi, 7 giorni con lettere, mese, anno, giorni di fila e record, calendario
di 4 settimane dal lunedì, livelli dei grigi, durate, dati vuoti; voce di Altro, apertura
della schermata, ritorno alla Home dalla barra) · sintassi 29 file.

Emulatore (profilo con statistics.sqlite3 reale: 356 pagine in 8 giorni):

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| D1.1 | Tocco su «min oggi / giorni di fila» della Home → «Lettura» | OK | 70 |
| D1.2 | Numeri: 1 min oggi, 2 h 30 min in 7 giorni, 2 giorni di fila · record 6 (verificati con SQL sul database) | OK | 70 |
| D1.3 | Barre L…D con minuti, venerdì vuoto, oggi in nero; calendario 12 settimane con oggi bordato, legenda; più letti accanto; mese e anno sopra la barra | OK (prima versione: calendario sovrapposto ai totali, corretto) | 70 |
| D1.4 | ‹ → Home; Altro → «Statistiche di lettura» → Lettura; scheda Libreria dalla Lettura | OK | 71 |
| D1.5 | Errori Lua nel registro | nessuno | — |

Non provati: database assente (schermata di spiegazione: solo codice), obiettivo
giornaliero impostato (etichetta «oggi · obiettivo N min»), Kindle reale. Autore «N/A»
del database nascosto dopo la prova (modifica di una riga, non rivista nell'emulatore).

## D2 — Pannello rapido (4.0.0-alpha.8)

Automatici: 279/279 · `test_standalone.lua` 165/165 (percentuali, passi della luce con
limiti e range piccoli, calore a passi di 10, stato ed etichette con un dispositivo finto,
luce al minimo = spenta, + da spenta, interruttore, dispositivo senza luce/calore/Wi-Fi,
voce di Altro) · sintassi 30 file.

Emulatore (dispositivo emulato con luce e calore):

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| D2.1 | Tocco sulla barra di stato della Home → pannello: ora · Wi-Fi · batteria, Wi-Fi, luce, calore, notte, aggiorna, altre regolazioni, ⏻ | OK | 80 |
| D2.2 | Luce + due volte (50 → 70%), calore − (50 → 40%): etichette aggiornate sul posto | OK | 81 |
| D2.3 | Modalità notte attiva e di nuovo spenta | OK | 82 |
| D2.4 | «Altre regolazioni» → finestra nativa della luce con 70 e 40 | OK | 83 |
| D2.5 | Dalla Libreria: Wi-Fi spento → barra di stato senza «Wi-Fi»; riacceso → di nuovo «Wi-Fi» | OK | 84 |
| D2.6 | «Aggiorna lo schermo»: pannello chiuso, schermata ridisegnata | OK (il lampeggio non si vede nell'emulatore) | — |
| D2.7 | Errori Lua nel registro | nessuno | — |

Non provati: barra di stato della Lettura e voce di Altro dall'emulatore (stesso codice;
la voce è nei test), ⏻ dal pannello (stesso foglio di Altro), Kindle reale (scala della
luce, calore del Colorsoft, Wi-Fi vero).

## D3 — Obiettivi e storico (4.0.0-alpha.9)

Automatici: 279/279 · `test_standalone.lua` 180/180 (data in italiano, libri finiti
nell'anno, sidecar della cronologia con libro terminato / in lettura / senza sidecar /
voce di un fornitore, cella del calendario sotto il dito con spazi e giorni futuri,
etichette degli obiettivi, «Continua a leggere» senza terminati) · sintassi 30 file.

Emulatore (profilo di prova; «Romeo and Juliet» segnato terminato nel sidecar per la
prova e poi ripristinato dal backup):

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| D3.1 | Lettura: «Obiettivi» in alto, totali Mese · Anno · «Finito nel 2026: 1» | OK | 90 |
| D3.2 | Tocco sulla barra di sabato → «sabato 5 dicembre 2026 · 28 min · 30 pagine» e libri | OK | 91 |
| D3.3 | Tocco su un quadratino → sabato 28 novembre, 57 min (uguale al database) | OK | — |
| D3.4 | Obiettivi → Ogni anno → 12 libri: «1 di 12» subito | OK | 92 |
| D3.5 | Tocco su «oggi» → 30 minuti al giorno: «oggi · obiettivo 30 min»; anello nella Home | OK | 93 |
| D3.6 | Home: libro terminato fuori da «Continua a leggere», primo in Recenti | OK | 94 |
| D3.7 | Errori Lua nel registro | nessuno | — |

Non provati: obiettivi dal menu LibriMela > Home e interfaccia (stesse funzioni, nei
test), messaggio «Hai finito i libri recenti» (tutti terminati), Kindle reale.

## D4.1 — Tendina del lettore (4.0.0-alpha.10)

Automatici: `test_standalone.lua` 259/259 (anche: riga nel menu inferiore, menu separati) (dati del libro EPUB/PDF/CBZ/fornitore, righe
di avanzamento, inserimento idempotente della scheda, indice ricordato, centro/terzi del
bordo, hook installati una volta e tolti senza toccare quelli altrui, ripiego alla scheda
nativa, `describe` del registro); `test_librimela.lua` 279/279; Tascabile 170 (+ 2 noti su
Windows), nuovo test di `describe` (file scaricato, file online con il lettore, file non suo).

Emulatore (profilo lm4, modalità standalone, Tascabile del ramo con `describe`):

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| D4.1.1 | Dune: tocco al centro del bordo superiore → menu aperto sulla tendina (prima scheda), menu inferiore nativo presente | OK | 100 |
| D4.1.2 | Dati: copertina, Frank Herbert, «Capitolo 6», «In lettura», «Pagina 1764 di 7160 · 25%», letto 2 h 35 min, restano circa 80 h 56 min, 13 pagine al fine capitolo (come la barra di LibriMela) | OK | 100 |
| D4.1.3 | Slider della luce: tocco sul binario → valore e cursore aggiornati, tendina aperta | OK | 104 |
| D4.1.4 | Scheda nativa (segnalibri/navigazione) e ritorno alla tendina | OK | 104 |
| D4.1.5 | «Indice» → indice nativo sul capitolo corrente | OK | — |
| D4.1.6 | Tocco al centro della pagina → controlli Apple Books (invariati) | OK | — |
| D4.1.7 | «Home» → Home di LibriMela | OK | — |
| D4.1.8 | Fumetto CBZ: niente Cerca né capitolo, «Pagina 1 di 6 · 17%» | OK | 101 |
| D4.1.9 | Capitolo di Tascabile: «One Piece», «Capitolo 180», «MangaWorld», copertina della serie, «Capitolo · pagina 5 di 20 · 25%» | OK | 102 |
| D4.1.10 | Senza `describe` (Tascabile vecchio): titolo = nome del file (provato prima della modifica a Tascabile) | atteso | — |
| D4.1.11 | «Notte» → modalità notte con la tendina aperta e ridisegnata; di nuovo → giorno | OK | 103 |
| D4.1.12 | Errori Lua nel registro | nessuno | — |

Seconda versione dopo le osservazioni dell'utente sugli screenshot (menu in alto troppo
pieno, barra di avanzamento troppo grande, i due menu che si aprono insieme):

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| D4.1.13 | Tocco in alto → **solo** il menu in alto (KOReader aprirebbe anche quello in basso); avanzamento dentro la colonna del libro con barra sottile, capitolo con «13 pagine alla fine», tempi su una riga, slider affiancati | OK | 100 |
| D4.1.14 | Tocco nella zona in basso → **solo** il menu inferiore, con la riga Indice · Segnalibri · Cerca · Vai a · Aa · Home sopra le opzioni native (intatte) | OK | 105 |
| D4.1.15 | «Indice» dal menu inferiore → indice nativo | OK | — |
| D4.1.16 | Fumetto: niente Cerca anche nella riga in basso | OK | — |

Gli screenshot 101–103 mostrano la prima versione (azioni nella tendina, slider uno sotto
l'altro): dati e comportamento sono gli stessi.

## D4.3 — Libreria (emulatore Kindle 1272×1696, 06/12/2026)

Automatici: `test_standalone.lua` 290/290 (categorie, formato, `refine` con raccolte e
offline, preferenze salvate e vecchio filtro «pdf», riga di riepilogo).

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| D4.3.1 | Intestazione: Tutti · Libri · Manga · Comics + ricerca e filtri tondi, «18 titoli» | OK | — |
| D4.3.2 | Manga: One Piece (Tascabile, kind manga) e i due Berserk (cartella manga), «3 di 18 titoli» | OK | 110 |
| D4.3.3 | Foglio «Ordina e filtra»: maniglia, Fine, sei sezioni segmentate; cresce verso l'alto con «Azzera i filtri» | OK | 111 |
| D4.3.4 | Griglia 5 colonne + stato «In lettura»: riga «In lettura · Azzera» sotto l'intestazione | OK | 110 |
| D4.3.5 | Vista Elenco: righe con ⋯ a destra | OK | — |
| D4.3.6 | ⋯ su Dune: Apri, Informazioni sul libro, Aggiungi ai Preferiti, Mostra nella cartella | OK | 113 |
| D4.3.7 | Aggiungi ai Preferiti + Raccolta «Preferiti»: resta solo Dune, «In lettura · Preferiti» | OK | 112 |
| D4.3.8 | Riavvio di KOReader: Libreria riaperta con Elenco, In lettura e Preferiti | OK | — |
| D4.3.9 | «Azzera»: tornano tutti i titoli, vista invariata | OK | — |
| D4.3.10 | Comics: solo Fumetto-prova (CBZ fuori da cartelle manga, non da destra) | OK | — |

Nessun errore nel log di KOReader durante le prove. Non provati: «Solo offline» con una serie
di Tascabile non scaricata (serve la rete), «Mostra nella cartella», raccolte create in KOReader.

Non provati: Wi-Fi dalla tendina con una rete vera, «Aggiorna» e ⏻, PDF con indice,
slider del calore sul Colorsoft reale, Kindle reale, risoluzione Paperwhite.

## D4.2 — Design system e pannello rapido (emulatore Kindle 1272×1696, 06/12/2026)

Automatici: `test_standalone.lua` 290/290 (scala della luce, spegnimento in fondo alla barra,
calore su 24 livelli nativi con conversione, valori limitati, dispositivi senza luce/calore/Wi-Fi).

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| D4.2.1 | Tocco sulla barra di stato in Home: foglio «Controlli» con ora e batteria, cinque pulsanti, Luce e Calore, «Altre regolazioni della luce» | OK | 120 |
| D4.2.2 | Tocco sulla barra della luce all'80%: valore 88%, pomello spostato, foglio ricostruito | OK | — |
| D4.2.3 | Notte: tutto lo schermo invertito, foglio leggibile, pulsanti accesi distinguibili | OK | 121 |
| D4.2.4 | Interruttori accesi (Wi-Fi, Luce, Notte) neri con icona bianca; prima versione con `invert` = quadrato bianco, corretta con le icone `-on` | OK | 120 |
| D4.2.5 | Tendina del lettore con gli stessi servizi: Wi-Fi acceso nero, luce e calore affiancati | OK | 122 |

Nessun errore nel log. L'emulatore ha il calore 0–100 (nessuna scala nativa): i 24 livelli del
Colorsoft sono provati solo dai test automatici, **da verificare sul Kindle**. Trascinamento
dello slider non provato nell'emulatore (lo strumento fa solo tocchi).

## D4.4 — Menu inferiore del lettore (emulatore Kindle 1272×1696, 06/12/2026)

Automatici: `test_standalone.lua` 329/329. I test coprono:
- scelta corrente come in KOReader: valore più vicino, parità → il successivo, stringhe,
  tabelle, `current_func`, `args`;
- default salvato con la chiave `<prefix>_<name>`;
- tipo di opzione, visibilità, nome, frazione delle anteprime, schede;
- `enabled()` per modalità e impostazione;
- l'hook: menu LibriMela al posto di quello nativo; dopo un errore, menu nativo con la riga
  di azioni; impostazione spenta; dialog di un altro lettore.

`test_librimela.lua` 279/279, sintassi 33 file OK.

| # | Prova | Esito | Screenshot (dopo / prima) |
|---|---|---|---|
| D4.4.1 | EPUB, scheda Testo: dimensioni come segmenti; tocco su una dimensione → testo ridisegnato | OK | 130 / 135 |
| D4.4.2 | EPUB, scheda Margini: trascinamento dello slider → margini applicati, messaggio nativo «Margins set to…» | OK | — / 136 |
| D4.4.3 | Pressione lunga su un'opzione: conferma nativa «Set default … ?» | OK | 131 |
| D4.4.4 | EPUB: schede Pagina, Contrasto, Altro e Schermo aperte e usate | OK | — |
| D4.4.5 | CBZ: sette schede, tra cui Adatta; opzioni disabilitate in grigio | OK | 132 / 137 |
| D4.4.6 | CBZ, scheda Contrasto: slider e segmenti | OK | 134 / 139 |
| D4.4.7 | PDF, scheda Pagina | OK | 133 / 138 |
| D4.4.8 | Passaggio a una scheda più corta: nessun bordo rimasto sullo schermo (prima versione: bordo fantasma, corretto) | OK | — |
| D4.4.9 | Icone native trasparenti (prima versione: riquadri bianchi, corretto con `alpha`) | OK | — |
| D4.4.10 | `config_restyle = false`: menu nativo con la riga di azioni (screenshot «prima») | OK | 135–139 |

Nessun errore nel log di KOReader. L'emulatore ha KOReader in inglese, quindi i nomi delle
opzioni sono in inglese; sul Kindle sono tradotti da KOReader.

Non provati:
- modalità notte nel menu ridisegnato;
- ⋮ (altre opzioni), −/+ e pressione lunga sul nome;
- capitolo di Tascabile (usa le stesse tabelle dei CBZ);
- Kindle reale e risoluzione Paperwhite.

Incidente: `tools/emulatore.sh stop` chiudeva KOReader a metà scrittura e `history.lua` è
rimasto vuoto (solo nel profilo di prova). Avanzamento e note nei sidecar erano intatti; la
cronologia è stata ricostruita dai sidecar. `stop` ora attende fino a 15 s l'uscita di
KOReader. Dopo la correzione la cronologia viene salvata (613 byte).

## D4.5 — Tascabile dentro LibriMela (emulatore Kindle 1272×1696, 06/12/2026)

Automatici:
- `test_standalone.lua` 367/367. Coprono:
  - righe, titolo e altezza delle righe del foglio d'azioni;
  - voci di «Altro»; con una finestra ospite sopra, il file manager la chiude prima e la
    Cronologia no;
  - versione, `active()` (FileManager, modalità, SimpleUI), rifiuti di `attach`, azioni
    delle schede, colori;
- `test_librimela.lua` 279/279;
- sintassi 35 file OK;
- Tascabile 171 superati più i 2 noti su Windows; sintassi 77 file OK. Il nuovo test usa
  un'API finta e verifica:
  - integrazione, stile e tema `librimela`, titoli serif;
  - menu come foglio, e ripiego sul menu nativo se il foglio non si apre;
  - «Esplora» gestita da Tascabile, la scheda accesa che lo chiude, `host_origin`;
  - API di versione diversa, LibriMela non attivo o in errore: ignorati.

Nell'emulatore: Tascabile del ramo copiato nel profilo di prova (copia di prima in
`~/koreader-dev/backup/tascabile.koplugin-pre-d45`).

| # | Prova | Esito | Screenshot (prima / dopo) |
|---|---|---|---|
| D4.5.1 | «Esplora» dalla barra: Tascabile dentro le barre di LibriMela, Esplora accesa, sezioni come schede nel titolo, titoli serif | OK | 141 / 144 |
| D4.5.2 | Sezione Libreria di Tascabile | OK | — / 148 |
| D4.5.3 | Scheda di One Piece: pulsanti a pillola, «Riprendi» nero | OK | 142 / 145 |
| D4.5.4 | ⋯ della serie: foglio d'azioni con 12 voci, tutte visibili | OK | 143 / 146 |
| D4.5.5 | «Stato di lettura…»: secondo foglio con la scelta attuale spuntata, «Fine» lo chiude | OK | — |
| D4.5.6 | Tocco sulla barra di stato: pannello rapido di LibriMela sopra Tascabile | OK | 147 |
| D4.5.7 | Scheda «Home» da Tascabile: Tascabile chiuso, Home di LibriMela | OK | — |
| D4.5.8 | Serie aperta dalla card della Home: scheda «Home» accesa (prima versione: «Libreria», corretta con `host_origin`) | OK | 149 |
| D4.5.9 | «Altro» sopra Tascabile → «Statistiche di lettura»: Tascabile chiuso, schermata Lettura (prima versione: schermata aperta sotto Tascabile, corretta) | OK | 151 |
| D4.5.10 | ⋯ di Dune nella Libreria: foglio d'azioni (Apri, Informazioni, Preferiti, Mostra nella cartella) | OK | 150 |
| D4.5.11 | Capitolo di Tascabile: menu inferiore ridisegnato (caso non provato in D4.4) | OK | 140 |

Nessun errore nel log. Tocco su una copertina della Home di Tascabile (vecchio aspetto):
riprende il capitolo nel lettore, come prima.

Non provati:
- modalità notte con Tascabile integrato;
- Paperwhite e Kindle reale;
- ricerca nelle fonti e download (serve la rete);
- ritorno dal lettore dopo un capitolo: la scheda accesa diventa «Libreria».

## D4.6 — Revisione visiva (emulatore Kindle 1272×1696, 06/12/2026)

Automatici:
- `test_standalone.lua` 388/388 (+21: Raccolte, nome del pulsante, interruttori, ritorno
  sotto un ospite, `on_refresh`);
- `test_librimela.lua` 279/279; sintassi 35 file;
- Tascabile 172 + 2 noti su Windows (nuovi casi: icone di notte, `on_refresh`).

Revisione delle 15 schermate: `VISUAL_REVIEW_D4.md` (prima e dopo, osservazioni, schermate
native rimaste).

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| D4.6.1 | Home con Prova-2col (PDF) prima card: copertina dentro il riquadro, niente riga vuota senza autore | OK | 160 |
| D4.6.2 | Libreria, elenco: Prova-2col senza riga vuota; ⋯ allineati | OK | 161 |
| D4.6.3 | Libreria, griglia 4 dal foglio «Ordina e filtra» | OK | 162, 163 |
| D4.6.4 | «Altro › Raccolte»: foglio con Preferiti e «Gestisci le raccolte (KOReader)»; Preferiti apre la Libreria filtrata con «Azzera» | OK | 164, 166, 167 (prima: 165) |
| D4.6.5 | Tendina EPUB (Dune) e manga (capitolo di One Piece) | OK | 168, 174 |
| D4.6.6 | Menu inferiore EPUB e manga; pulsante «Libreria» quando il libro viene dalla Libreria | OK | 170, 176 |
| D4.6.7 | Capitolo di Tascabile chiuso: torna la scheda della serie con «Libreria» accesa; ‹ riporta alla Libreria di LibriMela (prima: la Libreria copriva la scheda) | OK | 175 |
| D4.6.8 | Pannello rapido dalla barra di stato | OK | 177 |
| D4.6.9 | Notte: Home; Tascabile aperto e «Notte» dal pannello rapido, icone senza quadrato chiaro (prima versione: quadrati, corretta) | OK | 178, 179 |
| D4.6.10 | «LibriMela › Home e interfaccia»: i due interruttori, accesi | OK | 181 |
| D4.6.11 | Schermate native rimaste: altre schede del menu superiore, Indice, Segnalibri, impostazioni | native | 169, 171, 172, 180, 182 |
| D4.6.12 | Errori Lua nel log; `history.lua` e libreria di Tascabile intatti | nessuno; intatti | — |

Non provati:
- Kindle reale e Paperwhite;
- interruttori spenti nell'emulatore (solo test automatici);
- ricerca e download di Tascabile (serve la rete).

## D4.7 — Menu in alto, Indice e Segnalibri (emulatore Kindle 1272×1696, 06/12/2026)

Automatici:
- `test_standalone.lua` 437/437 (+49: tipi di riga, freccia del sottomenu, icone delle
  schede, hook dopo `updateItems`, pagina vuota, tendina, interruttore, modalità nativa,
  errore contenuto, `uninstall`, linee di Indice/Segnalibri, segno dell'elenco anche con
  un errore di KOReader, interruttore in «Home e interfaccia»);
- `test_librimela.lua` 279/279; sintassi 36 file.

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| D4.7.1 | Libreria, menu in alto: strumenti, impostazioni, impostazioni della libreria (casella per «Read timer», interruttori, ›) | OK | 186–188 (prima: 183–185) |
| D4.7.2 | Sottomenu «LibriMela» e ritorno | OK | 189 |
| D4.7.3 | «Night mode» dall'interruttore: notte accesa e spenta | OK | 190 |
| D4.7.4 | Lettore (Dune): tendina con la nuova barra; schede testo, impostazioni, navigazione (voci spente in grigio) | OK | 191–193, 200 (prima: 198, 199) |
| D4.7.5 | Elenco dei caratteri: ogni nome nel proprio carattere, ✓ sulla scelta | OK | 194 |
| D4.7.6 | «Typography rules»: interruttori accesi e spenti | OK | — |
| D4.7.7 | «Menu di KOReader ridisegnati» spento: righe native subito; riacceso: righe ridisegnate | OK | 196, 197 |
| D4.7.8 | Indice: titolo in serif, icone LibriMela, linee sottili; righe di KOReader | OK | 201 (prima: 195) |
| D4.7.9 | Segnalibri: vuoto e con un segnalibro di prova (aggiunto e poi tolto dall'angolo) | OK | 202 |
| D4.7.10 | Errori Lua nel log; `history.lua` intatto (786 byte) | nessuno; intatto | — |

Corretti durante la prova: linee sottili spostate a metà schermo (`resetLayout()` del
gruppo dopo lo scambio) e linea coperta dalla sottolineatura bianca della riga (altezza
del contenuto nativo); icona della libreria doppia nel lettore (D55).

Non provati:
- Kindle reale e Paperwhite (bianco e nero);
- lingue da destra a sinistra (le righe restano native per scelta);
- menu con molte pagine di plugin di terze parti.

## D4.8 — Finestre di KOReader, frecce e Obiettivi (emulatore Kindle 1272×1696, 06/12/2026)

Automatici:
- `test_standalone.lua` 475/475 (+38: mappa delle icone e file svg presenti, cornice della
  finestra con ricerca in ampiezza, limite di profondità e cicli, linee sottili grigie e
  nere ricolorate una volta sola, barre e non-linee intatte, `restyleWindow`, hook di
  `IconWidget.init` con file esplicito rispettato, hook dopo `init` e `update`, interruttore
  spento, modalità classica, errore contenuto, `uninstall`, testi delle scelte degli Obiettivi);
- `test_librimela.lua` 279/279; sintassi 37 file.

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| D4.8.1 | Obiettivi: foglio con minuti al giorno e libri all'anno; scelta 15 min salvata, «oggi · obiettivo 15 min» dopo la chiusura; poi rimesso 30 | OK | 207, 208 (prima: 203, 204) |
| D4.8.2 | «Vai a pagina»: angoli, bordo grigio, linee chiare; «Cancel» chiude | OK | 210 (prima: 205) |
| D4.8.3 | «Autoturn» (DateTimeWidget): cornice e linee | OK | 211 (prima: 206) |
| D4.8.4 | Indice: chevron al posto dei triangoli e delle frecce di pagina; tocco su «DUNE» espande la voce (chevron giù) | OK | 212, 213 (prima: 195) |
| D4.8.5 | Selezione di testo: scelte dell'evidenziazione con cornice e linee; chiuse senza evidenziare | OK | 215 |
| D4.8.6 | Dizionario (nessun dizionario installato): finestra nativa con icone LibriMela | OK (resta nativa) | 214 |
| D4.8.7 | Interruttore «Menu e finestre di KOReader ridisegnati» spento: «Vai a pagina» di KOReader; riacceso | OK | 216, 217 |
| D4.8.8 | Errori Lua nel log | nessuno | — |

Profilo di prova dell'emulatore: lo `stop` alla fine delle schermate «prima» (lettore
aperto) ha lasciato `history.lua` vuoto (0 byte) nel profilo `kindle_us_lm4a`, nonostante
l'attesa di KOReader. Ricostruito dai sidecar dei libri (4 voci; avanzamento e statistiche
intatti, sono nei sidecar e nel database). `tools/emulatore.sh stop` ora copia
`history.lua` prima di fermare KOReader e lo rimette se resta vuoto; allo stop successivo
`history.lua` è rimasto pieno (613 byte). Riguarda solo l'emulatore, non il Kindle.

Non provati:
- conferme (`ConfirmBox`, `MultiConfirmBox`) e messaggi (`InfoMessage`) nell'emulatore:
  solo test automatici (stessa cornice delle finestre provate);
- `SpinWidget`, `DoubleSpinWidget`, `RadioButtonWidget` nell'emulatore (provato il
  `DateTimeWidget`);
- Kindle reale e Paperwhite (bianco e nero).
## D4.9 — Controlli interni e schermate native rimaste (emulatore Kindle 1272×1696, italiano, 06/12/2026)

Automatici:
- `test_standalone.lua` 505/505 (+30: tipi di controllo, ricerca dei controlli non dentro
  pulsanti e righe di pulsanti, pillole con chevron della stessa altezza, pulsanti senza
  bordo intatti, idempotenza, barre, righe di pulsanti, campi di testo, notifiche, titoli,
  chiavi delle informazioni sul libro, hook di TitleBar, InputText, Notification,
  NumberPicker, Button, interruttore spento, `uninstall`, raccolte con l'aspetto degli elenchi);
- `test_librimela.lua` 279/279; sintassi 37 file.

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| D4.9.1 | Altre regolazioni della luce: cornice, pillole, barra, calore; + e − cambiano luce e calore (50 → 51 → 50), angoli intatti dopo il tocco | OK | 226, 227, 237 (prima: 218) |
| D4.9.2 | Informazioni sul libro (Libreria, pressione lunga → «Informazioni sul libro»): titolo serif, chiavi grigie | OK | 228 (prima: 219) |
| D4.9.3 | Raccolte di KOReader: elenco e «Preferiti» con titolo serif e linee chiare | OK | 229, 230 (prima: 220) |
| D4.9.4 | Mappa del libro e Navigatore di pagina: titolo serif | OK | 231, 232 (prima: 221, 222) |
| D4.9.5 | Dizionario (pressione lunga su una parola): cornice e linee | OK | 233 (prima: 223) |
| D4.9.6 | «Vai alla pagina»: campo arrotondato (nero: il campo è attivo) | OK | 234 (prima: 224) |
| D4.9.7 | Tempo volta pagina: pillole con chevron; ▲ porta i minuti a 01; chiuso senza impostare | OK | 235, 236 (prima: 225) |
| D4.9.8 | Notte dal pannello rapido: finestra della luce invertita correttamente; notte spenta | OK | 238 |
| D4.9.9 | Errori Lua nel log; `history.lua` dopo tre stop | nessuno (dopo la correzione cdata); 613 byte, intatto | — |

Corretti durante la prova: confronto di colori cdata con nil (finestra della luce rimasta
nativa al primo avvio, errore contenuto e scritto nel log); raggio dei pulsanti colorati
azzerato da KOReader dopo il tocco.

Non provati:
- notifica (`Notification`) nell'emulatore: la notifica di «Aggiungi questa pagina ai
  preferiti» non è comparsa nello screenshot; solo test automatici;
- `RadioButtonWidget`, `SpinWidget`, `DoubleSpinWidget` nell'emulatore;
- trascinamento degli slider (D4.11), Paperwhite, Kindle reale.

## D4.10 — Home, Libreria, tendina, Indice, statistiche (emulatore Kindle 1272×1696, italiano, 06/12/2026)

Test automatici: `test_standalone.lua` 612/612 (prima 505), `test_librimela.lua` 279/279,
sintassi 37 file; Tascabile 172 + 2 noti su Windows (lupa), sintassi 77 file.

| # | Prova (emulatore) | Esito | Screenshot |
|---|---|---|---|
| D4.10.1 | Tendina di Dune: «Luce» e «Calore» con il valore, pagina a sinistra e % a destra, barra, stato su una riga, tempi | OK | 239 |
| D4.10.2 | Trascinamento reale dello slider della luce da 50% a 90% | un solo ridisegno al rilascio, copertina rimasta | 239 |
| D4.10.3 | Orologio in basso nel menu in alto (tutte le schede): «22:35 · Wi-Fi · 0%» | OK | 239 |
| D4.10.4 | «Home e interfaccia › Tendina del libro»: tre interruttori e «Azioni rapide» | OK | 240, 241 |
| D4.10.5 | «Cerca» tolto dalle azioni rapide → salvato, assente nel menu in basso alla riapertura; «Ripristina» toglie la chiave | OK | 241 |
| D4.10.6 | Libreria a elenco raggruppata per autore | OK, gruppi ordinati, «Autore sconosciuto» in fondo | 242 |
| D4.10.7 | Manga raggruppati per serie con le fonti reali (MangaWorld, WeebCentral); One Piece «1 nuovo» in grassetto | OK | 243 |
| D4.10.8 | ⋯ › «Categoria…» → Comics: Dune passa a Comics, valore salvato nel sidecar; «Automatica» lo riporta tra i Libri | OK | 244 |
| D4.10.9 | ⋯ › «Raccolte…»: foglio con le raccolte spuntate; pulsante delle raccolte nella Libreria | OK (aggiunta e rimozione: test automatici) | 245 |
| D4.10.10 | Home: riga «Raccolte» con «Preferiti 1», tocco → Libreria filtrata | OK | 246 |
| D4.10.11 | Preferenze della Libreria rimesse (griglia 4, Libri, nessun gruppo) | OK | — |
| D4.10.12 | Indice di Dune: puntini chiari, numeri grigi, «Capitolo 6» (corrente) nero in grassetto | OK | 247 |
| D4.10.13 | Indice: espansione di «DUNE» con i sottocapitoli, colori mantenuti | OK | — |
| D4.10.14 | Segnalibri di Dune | nessun segnalibro: «Nessun elemento» (colori provati solo nei test) | — |
| D4.10.15 | Home: didascalia della card su fondo grigio, barra e % per i libri, «1 nuovo · Cap. 180 · 25%» per One Piece | OK | 248 |
| D4.10.16 | Errori Lua nel log; `history.lua` | nessuno; 613 byte, intatto | — |

Solo test automatici: Home senza cronologia (`pickShelf`), registro dei libri finiti e alias
md5 delle statistiche, filtro per fonte e «Con capitoli nuovi» oltre all'aspetto del foglio.
Non provati: Paperwhite, Kindle reale, PDF e CBZ nella tendina dopo D4.10 (D4.11).

## D4.11 — Revisione tecnica e QA (emulatore in italiano, 06/12/2026)

Test automatici: `test_standalone.lua` 622/622 (10 nuovi: installazione tutto o niente di
`touch_menu`, `dialogs`, `reader_tab` con una classe che rifiuta la sostituzione; ripiego
della tendina senza altre schede), `test_librimela.lua` 279/279, sintassi 37 file;
Tascabile 172 + 2 noti su Windows (lupa), sintassi 77 file.

Revisione del codice (letta, non eseguita): hook di classe installati una volta per
processo, idempotenti, ripristinati da `uninstall()` solo se ancora nostri; `integration/ui`
agisce solo sull'istanza della finestra ospite; nessun modulo di LibriMela o Tascabile
scrive `history.lua` (solo `ReadHistory:_flush` di KOReader, che tronca e poi riscrive).

| # | Prova (emulatore) | Esito | Screenshot |
|---|---|---|---|
| D4.11.1 | PDF (Prova-2col): tendina con copertina, «Pagina 1 di 2», 50%, stato | OK | 249 |
| D4.11.2 | CBZ (Fumetto-prova): tendina, «Pagina 1 di 6», 17% | OK | — |
| D4.11.3 | Notte dalla tendina del CBZ e ritorno al giorno | OK | 250 |
| D4.11.4 | Menu in basso del CBZ (Contrasto, Schermo) | OK | — |
| D4.11.5 | Rotazione orizzontale dal menu in basso e ritorno in verticale | OK, menu ridisposto | 251 |
| D4.11.6 | «Esplora» di Tascabile 0.12 con le barre di LibriMela | OK | 252 |
| D4.11.7 | Libreria con 1519 libri (1500 collegamenti a un EPUB in una cartella di prova, poi tolta): apertura | meno di 1,5 s compreso lo screenshot | — |
| D4.11.8 | Elenco raggruppato per autore su 1519 libri | circa 1,5 s; libri non ancora indicizzati in «Autore sconosciuto» | 253 |
| D4.11.9 | Preferenze della Libreria rimesse e salvate (griglia 4, Libri, nessun gruppo) | OK in `settings/librimela.lua` | — |
| D4.11.10 | Risoluzione Paperwhite 5 (1236×1648): Home, Libreria | OK | 254 |
| D4.11.11 | Paperwhite: tendina di Dune (capitolo, pagine, tempi) e menu in basso | OK | 255 |
| D4.11.12 | Libreria vuota (profilo nuovo, SimpleUI disattivato solo lì): Home e Libreria | solo i messaggi «Nessun libro…», nessuna sezione vuota | 256, 257 |
| D4.11.13 | `history.lua` dopo quattro stop | 613 byte, intatto | — |
| D4.11.14 | Errori Lua nel log (tutte le prove) | nessuno | — |

Non provati: Kindle reale (prove dell'utente con la alpha.12), Paperwhite in bianco e nero
reale, rete vera (ricerca e download di Tascabile), tempi su dispositivo.

## D5 — Audit UI/UX (4.0.0-alpha.13, 07/12/2026)

### Automatici (Windows, lupa/LuaJIT 2.1)

| Suite | Risultato |
|---|---|
| `python -I tools/run_tests.py <lupa> src/koreader/plugins/librimela.koplugin` | 282/282 (+3: fumetti senza «Cerca nel libro», ritorno della ricerca, larghezza del menu) |
| `… test_standalone.lua` | 650/650 (da 622 della alpha.12: schermate Cerca e Altro, gruppi e icone, versioni, conferma dell'interfaccia nativa, ricerche recenti, titoli-codice, cornice della tendina, scheda di provenienza, UI API MINOR 2, ordine semver delle pre-release) |
| `python -I tools/luacheck_syntax.py <lupa> src` | 40 file, 0 errori |

### Emulatore (WSL, KOReader v2026.07.2, istanza separata `SEP=1`, schermo :79)

Profilo Kindle 1272×1696 (`KINDLE=1`), profilo di prova `~/koreader-dev/lm-inst/kindle_us`
copiato da `kindle_us_lm4a`; le altre istanze (Tascabile su :77, altre sessioni) non sono
state fermate né modificate. Foto in `docs/development/ui-audit/`.

| Prova | Esito |
|---|---|
| Home, Libreria (Libri, Comics), Cerca (vuota e con risultati), Altro | ok (A001, A002, A080, A004, A004b, A005) |
| Statistiche da Home e da Altro: scheda accesa giusta | ok dopo la correzione (A051b) |
| Raccolte, Spegni, Controlli dal nuovo Altro | ok (A053, A054, A090) |
| ⋯ di un libro con icone | ok (A060) |
| Tendina del lettore: cornice grigia (pixel in alto 187 invece di 0) | ok (A020) |
| PDF: pagina, barre, menu inferiore, pillole, tendina | ok; icone di zoom native annotate (A070–A074) |
| CBZ: pagina, barre, pillole senza «Cerca nel libro» | ok dopo la correzione (A081–A083) |
| Notte: Controlli, Home, Libreria | ok, copertine non invertite (A090–A092) |
| Orizzontale: pagina, barre, pillole larghe come in verticale; ritorno in verticale | ok dopo la correzione (A093–A095) |
| Paperwhite 1236×1648: Altro, Cerca | ok (A100, A101) |
| Registro degli errori dell'emulatore dopo ogni sequenza | nessun errore |

### Non eseguito

Lettore di Tascabile in rete, interfaccia in inglese, tastiera, dizionario,
evidenziazioni, Kindle reale (vedi `UI_AUDIT.md`, «Non verificato»).

### Aggiornamento in-app alpha.12 → alpha.13 (emulatore, profilo separato)

Offerta con le note, installazione con SHA-256 verificato, riavvio con la alpha.13, dati
intatti (219 file su 220 identici, cambia solo la data dell'ultimo controllo), nessuna
nuova offerta al controllo successivo. Dettagli e foto in `RELEASE_STATUS.md`.

### 4.0.1 — azioni di spegnimento e icone dei cursori (07/12/2026)

Test automatici: 3.x 285/285 (nuovi: Spegni → `askForPowerOff`, Sospendi → `suspend`,
Riavvia ed Esci in broadcast, anche dalla libreria), 4.0 650/650, sintassi 0 errori.
Emulatore (profilo separato, Home autonoma, Controlli): tocchi accanto alle icone, fuori
dal disegno: luce 50 → 48 % (−3, +1), calore 50 → 45; «Spegni» chiede conferma
(«Sei sicuro di voler spegnere il dispositivo?»); «Riavvia KOReader» fa ripartire il
processo (nuovo `luajit reader.lua` alle 02:13:14); «Sospendi» manda `onSuspend` e
mostra lo screensaver. Kindle reale: non ancora provato.

Avvisi (ConfirmBox, MultiConfirmBox, InfoMessage) come su iOS (`dialogs.lua`,
`DL.restyleAlert`): test 4.0 664/664 (nuovi: allineamento, titolo + messaggio, finestre con
immagine e testo a scorrimento lasciate a KOReader, spazio sopra e prima dei pulsanti).
Emulatore: «Spegni» da Altro (A131, prima B131) e «Torna all'interfaccia nativa» con titolo in
grassetto e messaggio centrato (A132). InfoMessage solo nei test automatici. Kindle: non provato.

## 4.1.2 — riga Tascabile in Altro › Aggiornamenti (07/12/2026)

Segnalazione dalla sessione di Tascabile, verificata nel sorgente di KOReader:
`frontend/pluginloader.lua` avvolge i gestori `on…` dei plugin in una `HandlerSandbox`,
cioè una tabella con `__call`. Per questo `type(...) == "function"` falliva. Corretto con
`Nav.callable`.

| Suite | Risultato |
|---|---|
| 3.x | 288/288 |
| 4.0 | 733/733 (nuovi: gestore avvolto riconosciuto e chiamato, riga di ripiego, `Nav.callable`) |
| sintassi | 39 file, 0 errori |

Emulatore di LibriMela (`lm-inst`): non provato, perché Tascabile non è nel profilo.
Prova dal vivo della sessione di Tascabile nel suo emulatore isolato (:87, KOReader
v2026.07.2, HandlerSandbox attiva, LibriMela `ce761c0`), annotata nel TEST_RESULTS di
Tascabile (commit `d11ed50`):
1. Tascabile sul ramo (`c1c22d2`, con `onTascabileCheckUpdates`): compare la riga
   «Tascabile»; con Tascabile chiuso risponde «Hai già l'ultima versione (0.13.0)». OK.
2. Release Tascabile 0.13.0 (solo i metodi avvolti da KOReader): compare la riga di
   ripiego «Tascabile: apri Altro › Aggiornamenti» e apre Tascabile su Esplora. OK.

## 4.1.1 — correzioni dalle prove sul Kindle (07/12/2026)

### Automatici (Windows, lupa/LuaJIT 2.1)

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 288/288 |
| 4.0 (`test_standalone.lua`) | 729/729 (nuovi: modalità salvata aprendo la Home e riavvio, guardia d'avvio a 2 avvii e flag vecchio, testo dell'ultimo avvio, gesto dall'alto, tendina nel menu della libreria — inserimento, apertura, terzi del bordo, indice salvato nella numerazione di KOReader, ricostruzione, modalità nativa, disinstallazione —, colori dei grafici e `W.fill`, Altro › Aggiornamenti) |
| sintassi | 39 file, 0 errori |

### Emulatore (profilo isolato `lm-inst`, schermo :79, codice della 4.1.1)

- Tre avvii di fila in modalità standalone: sempre la Home (A185).
- Scorrimento dall'alto sulla Home: menu di KOReader con la tendina come prima scheda (A180) e la scheda impostazioni accanto (A181). Chiusura con Esc.
- Statistiche con `color_rendering` acceso: barre, calendario e legenda arancioni (A182). Prima della correzione con `paintRectRGB32` i colori uscivano grigi.
- Altro con la voce Aggiornamenti e la riga delle versioni sopra la barra (A183); foglio Aggiornamenti (A184): nell'emulatore solo LibriMela, perché Tascabile non è nel profilo e l'emulatore non ha aggiornamenti di KOReader (`hasOTAUpdates` = no).

### Non verificato

- Sul Kindle: nessuna prova (il Kindle non era collegato). In particolare la causa esatta del ritorno alla libreria nativa sul dispositivo non è confermata: corretta la strada del gesto/menu «Home» in modalità nativa e resa più tollerante la guardia d'avvio; la riga «Ultimo avvio» della diagnostica dirà il motivo.
- Righe Tascabile e KOReader del foglio Aggiornamenti: solo test automatici.
- Gesto «LibriMela: Home» in modalità nativa nell'emulatore: solo test automatici.

## 4.1.0 — UI Integration API 1.3 e finestre di KOReader (07/12/2026)

### Automatici (Windows, lupa/LuaJIT 2.1)

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 288/288 (nuovi: «UI pieces for API 1.3»: contatore, barra, stati, indietro, sottotitolo costruiti con i widget) |
| 4.0 (`test_standalone.lua`) | 690/690 (nuovi: 16 per la MINOR 3 con inoltri e fallback 1.2, 5 per il piè di pagina della tendina, 3 per l'elenco reti, 2 per la tastiera) |
| sintassi | 39 file, 0 errori |

### Emulatore (profilo isolato `lm-inst`, schermo :79, codice della 4.1.0)

Finestre di KOReader aperte una per una (dizionario, menu dell'evidenziazione, nota,
note ed evidenziazioni, mappa del libro, navigatore di pagina, cronologia, gestione
estensioni, menu su più pagine, reti Wi-Fi, password con tastiera virtuale): foto
A150–A169, prima B158, B160, B161; schede K01–K11 in `UI_AUDIT.md`. Trovati e corretti:
ora sopra la freccia di pagina della tendina, cornice nera dell'elenco reti, cornice nera
della tastiera. Tastiera provata: 4 caratteri scritti, maiuscole (la cornice resta grigia
dopo il cambio di livello).

Schermata ospite costruita solo con l'API 1.3 (plugin di prova `tools/audit/lmprobe.koplugin`,
non incluso nel pacchetto): tutti i pezzi nuovi, `confirm`, `input`, `toast`, indietro che
chiude l'ospite (A163, A165–A168).

Regressioni: Home, Libreria, Cerca, Altro, tendina del lettore, foglio Spegni e avviso di
spegnimento invariati.

Non provato: reti Wi-Fi vere (l'emulatore non ha `wpa_supplicant`), un dizionario
installato, Kindle reale.

## 4.2.0 — D6.1 correzioni funzionali prioritarie (07/12/2026)

### Automatici (Windows, lupa/LuaJIT 2.1)

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 290/290 (nuovi: `Controls.tapReady`, guardia di 0,4 s del foglio alimentazione) |
| 4.0 (`test_standalone.lua`) | 779/779 (nuovi: tendina globale `isTopDrawerGesture`/`enableTopDrawer`/`openTopDrawer`, `swallowTaps`, «Altro» = leave, `currentTab`; Router `resume`/`native_fm`/`resumeScreen`; hook di `onHome` con override di un altro plugin prima e dopo; scheda ⚙ di KOReader; `searchFieldHit`; modello del centro aggiornamenti `update_center`) |
| sintassi | 41 file, 0 errori |

### Emulatore (profilo isolato `lm-audit/kindle_us`, schermo :79, Tascabile 0.13.0)

Codice di lavoro della 4.2.0 (stringa di versione ancora 4.1.2 durante le prove).
Foto in `ui-audit/d61/`.

| Prova | Esito | Foto |
|---|---|---|
| Swipe dall'alto su Esplora di Tascabile | tendina aperta | `emu-D61-esplora-tendina` |
| Tocco fuori dalla tendina su Esplora | chiusa, nessuna riga attivata sotto | `emu-D61-chiusura-esplora` |
| Swipe dall'alto sul Download Manager di Tascabile, poi tocco fuori | aperta, poi chiusa senza effetti | `emu-D61-download-tendina`, `-download-chiusa` |
| Swipe dall'alto sulla scheda di una serie, poi tocco fuori | aperta, poi chiusa senza effetti | `emu-D61-serie-tendina`, `-serie-chiusa` |
| «Altro» dalla barra dentro Tascabile | schermata Altro di LibriMela | `emu-D61-altro-da-esplora` |
| Altro › Impostazioni di KOReader | menu del file manager sulla scheda ⚙ | `emu-D61-impostazioni-ko` |
| Altro › Aggiornamenti | schermata con LibriMela (stato e ultimo controllo), Tascabile 0.13.0 («Apri Tascabile» con la nota), KOReader (nessun OTA nell'emulatore) | `emu-D61-aggiornamenti2` |
| Cerca: risultati, poi ✕ | campo vuoto e ricerche recenti | `emu-D61-cerca-risultati`, `-cerca-svuotata` |
| File manager nativo (da Altro) → EPUB → tendina del lettore → casa | Home di LibriMela | `emu-D61-p003-*` |
| Altro › Spegni | foglio sopra la barra; tocco sulla barra chiude senza agire | `emu-D61-alimentazione`, `-alimentazione-tab` |

Non provato: ricerca online di Tascabile con il campo vuoto fino ai risultati (solo test
automatici), azione «Controlla» di Tascabile (la 0.13.0 non la offre), aggiornamento OTA di
KOReader, Kindle reale.

Aggiornamento in-app 4.1.2 → 4.2.0 dalla release pubblicata: provato nell'emulatore (offerta con le note, SHA-256 verificato, riavvio, «Aggiornato»; dati intatti), foto `emu-D61-offerta-420`, `emu-D61-aggiornato-420`.

## 4.3.0 — D6.2 Content API 1.1 e Libreria (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 290/290 |
| 4.0 (`test_standalone.lua`) | 815/815 (nuovi, 36: registro 1.1 con fornitore 1.0 e 1.1, ordine e normalizzazione delle azioni, conferma, esecuzione sincrona, asincrona, con errore e con doppia risposta, `changed`, stato, avanzamento, provenienza, `uid`, filtro «Solo offline», testo degli errori, messaggi, testo di conferma, Home e Libreria in ascolto del registro, stati al singolare) |
| sintassi | 41 file, 0 errori |

Il controllo «library: open() listens» fallisce senza la correzione e passa con la
correzione (provato togliendo la modifica).

### Emulatore (profilo isolato, :79, Tascabile 0.13.0 + fornitore di prova `lmcontent`)

| Prova | Esito | Foto (`ui-audit/d62/`) |
|---|---|---|
| ⋯ di una serie 1.1 | azioni con icone nell'ordine di LibriMela, «Scarica» nascosta se già scaricata, «Togli» in fondo | `emu-D62-azioni-dichiarate` |
| Aggiungi ai preferiti | il menu dopo offre «Togli dai preferiti» | — |
| Segna come letto | il menu dopo offre «Segna come da leggere» | — |
| Togli dalla libreria | conferma con il testo del fornitore; dopo «Togli» la Libreria passa da 22 a 21 titoli da sola | `emu-D62-conferma-togli`, `emu-D62-tolta-21-titoli` |
| Scarica (asincrono, 1,5 s) | messaggio «Scaricato: Prova Tre» alla fine, riga da «Solo online» a «Scaricato» | `emu-D62-azioni-online-scarica`, `-scaricamento-asincrono`, `-scaricato` |
| Azione che fallisce | messaggio d'errore (prima della correzione con `file.lua:53:`, ora tolto: verificato solo dai test) | `emu-D62-errore-prima` |
| Avanzamento e stato del fornitore | barra 30% e 100%, «In cache» | `emu-D62-avanzamento-fornitore` |
| Tascabile 0.13.0 (1.0) | ⋯ di One Piece con le sue tre righe, come prima | `emu-D62-tascabile-1.0-invariato` |

Dopo la pubblicazione, con la release v4.3.0 installata dall'updater integrato (4.2.0 → 4.3.0:
offerta con le note, SHA-256 verificato, riavvio, «Installata 4.3.0 · Aggiornato»): riga
«Terminato» al singolare, messaggio «Azione che fallisce non riuscita: errore di prova» senza
`file.lua:N:` (il registro di KOReader conserva il dettaglio), 22 titoli e scelte della Libreria
intatti. Foto `emu-D62-offerta-430`, `-aggiornato-430`, `-terminato`, `-errore-dopo`.

Non provato: un Tascabile che usa la 1.1 (non esiste ancora), Kindle reale.

## 4.4.0 — D7a accento arancio e Libreria secondo il mockup (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 298/298 (nuovi: `invertHex`, `isChromatic`, `paintHex` di giorno, di notte e in bianco e nero; costruzione di traccia, traccia con %, capsule, `Tint`; `listByline`; densità delle righe) |
| 4.0 (`test_standalone.lua`) | 815/815 |
| sintassi | 41 file, 0 errori |

### Emulatore (profilo isolato, :79, colori attivi)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| Libreria, elenco | segmenti a tutta larghezza, capsule Recenti/Filtri/Raccolte e ricerca, 6 righe con autore · fonte, stato, barra arancio e %, «Pagina 1 di 4» con frecce tonde, scheda Libreria arancio | `emu-D7-libreria-prima`, `-libreria-dopo` |
| Home | anello, barre di Continua a leggere e scheda Home arancio | `emu-D7-home-dopo` |
| Notte: Home, Libreria, Lettura | arancio resta arancio (anello, barre, grafico, calendario, scheda); grigi invertiti come prima | `emu-D7-home-notte`, `-libreria-notte`, `-lettura-notte` |
| Lettura di giorno | invariata | `emu-D7-lettura-giorno` |
| Aggiornamento in-app 4.3.0 → 4.4.0 dalla release pubblicata | offerta con le note, SHA-256 verificato, riavvio, «Installata 4.4.0 · Aggiornato», nessun errore nel log | `emu-D7-aggiorna-1`…`3` |

Non provato: modalità in bianco e nero (colori spenti) dopo il cambiamento (il codice usa il nero come prima, coperto dai test), foglio «Ordina per» della capsula Recenti, schede di Tascabile con l'API (`progressBar`), Kindle reale (inversione hardware: stessa regola, da verificare).

## 4.5.0 — D7 M-4 tendina inferiore (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 300/300 (nuovi: dimensione esplicita del Tint, cursore con A−/A+) |
| 4.0 (`test_standalone.lua`) | 826/826 (nuovi: `CP.label`, `CP.cap`, `CP.asSlider`, `CP.valueText`) |
| sintassi | 41 file, 0 errori |

### Emulatore (profilo isolato, :79, colori attivi)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| Prima: nome tagliato a sinistra («Espansione delle par...») | — | `emu-D7-tendina-prima-schermo`, `-prima-testo` |
| EPUB, tutte le schede | intestazione con ✕, schede in alto, nomi interi sopra, valore a destra, scelta in nero, cursori arancio | `emu-D7-tendina-schermo`, `-testo`, `-margini`, `-pagina`, `-contrasto`, `-altro` |
| A+ e scelta | 22 → 24 con A+ (testo più grande), «Larga» diventa nera; valori poi ripristinati | `emu-D7-tendina-scelta-larga` |
| ✕ | chiude la tendina | — |
| Tendina dall'alto del lettore | barra della pagina e cursore Luce arancio | `emu-D7-tendina-superiore-lettore` |
| PDF (`Prova-2col.pdf`), 7 schede | «Adatta» compresa; Contrasto (6 opzioni visibili) passa al formato compatto e sta nello schermo | `emu-D7-tendina-pdf-adatta`, `-pdf-compatta` |
| Notte (EPUB e PDF) | scelta bianca su nero, cursori arancio; di notte la scheda Altro del PDF ha un'opzione in più e passa al formato compatto | `emu-D7-tendina-notte-altro`, `-pdf-notte` |

Trovati e corretti durante la prova: il riempimento arancio del cursore restava nero perché il Tint misurava il contenitore vuoto 0 × 0, quindi ora ha una dimensione esplicita. Misurare il gruppo verticale a metà costruzione bloccava gli scostamenti e il disegno della tendina chiudeva KOReader: ora l'altezza si conta a mano e il disegno è protetto da `pcall`.

Aggiornamento in-app 4.4.0 → 4.5.0 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.5.0 · Aggiornato», nessun errore nel log (`emu-D7-aggiorna-450-3`…`5`).

Non provato: fumetti CBZ e capitoli di Tascabile (stesse tabelle `koptoptions` del PDF), bianco e nero, Kindle reale.

## 4.6.0 — D7 M-3 Cronologia (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 300/300 |
| 4.0 (`test_standalone.lua`) | 843/843 (nuovi: `history_model.lua` — giorni Oggi/Ieri/data, ore, voci filtrate, blocchi, pagine con l'intestazione ripetuta; schermata registrata in `Glue.SCREENS`; stato in `Router.state.cronologia`) |
| sintassi | 43 file, 0 errori |

### Emulatore (profilo isolato, :79, colori attivi)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| Altro → Cronologia | titolo, «7 titoli», Tutti selezionato, gruppo «Oggi», righe con ora · tipo · stato, barra arancio, ⋯, «Pagina 1 di 2» | `emu-D7-cronologia-tutti` |
| Filtro Manga | 1 titolo | `emu-D7-cronologia-manga` |
| Pagina 2 | l'intestazione «Oggi» si ripete | `emu-D7-cronologia-pagina2` |
| ⋯ in alto | Cronologia di KOReader, Togli i libri che non ci sono più | `emu-D7-cronologia-menu` |
| ⋯ del titolo | Apri, Informazioni sul libro, Togli dalla cronologia | `emu-D7-cronologia-libro` |
| Apri un libro e chiudilo (icona Casa della tendina) | si torna alla Cronologia, stessa pagina | `emu-D7-cronologia-ritorno` |
| ‹ Altro | torna ad Altro | `emu-D7-cronologia-altro` |

Trovato e corretto durante la prova: lo stato della schermata stava in `Router.state.history`, che è già l'elenco delle schermate visitate, quindi nessun filtro risultava scelto. Ora sta in `Router.state.cronologia`, con un test che lo controlla.

Aggiornamento in-app 4.5.0 → 4.6.0 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.6.0 · Aggiornato», nessun errore nel log (`emu-D7-aggiorna-460-1`…`3`).

Non provato: «Togli dalla cronologia» e «Togli i libri che non ci sono più» eseguiti davvero (solo i menu), gruppi «Ieri» e giorni precedenti (solo test automatici: il profilo ha letture solo di oggi), bianco e nero, Kindle reale.

## 4.7.0 — D7 M-2 Indice e annotazioni (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 300/300 |
| 4.0 (`test_standalone.lua`) | 867/867 (nuovi: `annotations_model.lua` — tipi come KOReader, filtri delle schede, conteggi, ordine per pagina e per data, etichette italiane, testo accorciato UTF-8, «Pag.», righe dell'indice, pagine di schede, colore chiaro dell'evidenziazione; installazione dopo `touch_menu`, ripiego sugli elenchi di KOReader, interruttore acceso) |
| sintassi | 45 file, 0 errori |

### Emulatore (profilo isolato, :79, colori attivi, EPUB «Dune»)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| Menu inferiore › Indice | schermata con ‹ Dune, schede, «310 capitoli», si apre sulla pagina del capitolo attuale (Capitolo 6 in grassetto), «Pagina 10 di 45» | `emu-D7-annotazioni-indice` |
| Schede vuote | messaggio con icona | `emu-D7-annotazioni-vuoto` |
| Segnalibro aggiunto nel libro, poi Segnalibri | scheda con capitolo e pagina | `emu-D7-annotazioni-segnalibri` |
| Evidenziazioni | testo su giallo chiaro (colore dell'evidenziazione) | `emu-D7-annotazioni-evidenziazioni` |
| ⋯ della scheda › Aggiungi una nota | finestra di KOReader, nota salvata, la scheda mostra la nota; compare in Note | `emu-D7-annotazioni-menu-voce`, `-nota-scrivi`, `-note` |
| ⋯ in alto | Indice di KOReader e Segnalibri di KOReader; l'Indice nativo si apre | `emu-D7-annotazioni-menu`, `-indice-nativo` |
| Tocco su Capitolo 5 | il libro va al Capitolo 5; riaperto, l'indice mostra Capitolo 5 in grassetto | `emu-D7-annotazioni-salto-capitolo`, `-capitolo-attuale` |
| Esporta annotazioni senza formati scelti | messaggio che chiede di scegliere un formato | `emu-D7-annotazioni-esporta` (testo poi accorciato) |
| Notte | fondo nero, evidenziazione grigia con testo chiaro, leggibile; notte poi spenta | `emu-D7-annotazioni-notte`, `-notte-indice` |

Trovati e corretti durante la prova: il riquadro di testo di KOReader dipingeva il proprio fondo bianco sopra il colore dell'evidenziazione (ora il testo si disegna come maschera); i gestori del plugin di esportazione sono tabelle richiamabili, non funzioni (ora `Nav.callable`).

Aggiornamento in-app 4.6.0 → 4.7.0 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.7.0 · Aggiornato», nessun errore nel log (`emu-D7-aggiorna-470-1`…`3`).

Non provato: «Ordina ›» (serve più di un'annotazione: solo test automatici), «Elimina», esportazione con un formato scelto, PDF e fumetti, bianco e nero, Kindle reale. Il segnalibro e la nota di prova non sono rimasti dopo l'arresto forzato dell'emulatore (KOReader non aveva salvato).

## 4.7.1 — correzioni dell'audit LM-064b, LM-026, LM-007a (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 307/307 (nuovi: origine dei cursori di Personalizza tema, `UI.sliderOriginX`, `UI.sliderFill` con valori positivi, negativi e a zero; testo di benvenuto della 4.x) |
| 4.0 (`test_standalone.lua`) | 871/871 (nuovi: `Data.folderName`, `Data.emptyLibraryText`) |
| sintassi | 45 file, 0 errori |

### Emulatore (profilo isolato, :79, colori attivi)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| Personalizza tema › Personalizza, valori a 0 % | nessun riempimento, pallino sullo zero | `emu-D7-personalizza-zero` |
| Spaziatura parole +20 %, Margini −20 % | tacca sullo zero, riempimento arancio dallo zero a destra e a sinistra; modifiche poi annullate con ✕ | `emu-D7-personalizza-origine` |
| Libreria, ricerca «zzqx1» | icona, «Nessun risultato», «Nessun libro corrisponde a «zzqx1».» | `emu-D7-libreria-nessun-risultato` |

Aggiornamento in-app 4.7.0 → 4.7.1 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.7.1 · Aggiornato» (`emu-D7-aggiorna-471-1`…`3`).

Non provato: Libreria davvero vuota e primo avvio con un profilo nuovo (servirebbe il profilo vuoto dell'audit: solo test automatici), bianco e nero, Kindle reale.


## 4.8.0 — statistiche «Più letti» e «Finiti nel 2026», LM-114/115/116 (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 307/307 |
| 4.0 (`test_standalone.lua`) | 902/902 (nuovi: periodi, riga del tempo con «meno di 1 min», data «Finito il…», elenco e anni dei finiti, pagine, `Data.entryFile`, `md5s` di `mergeBooks`, `Data.mergeAliases`; sorgenti: collegamenti da Lettura, schermata registrata, ritorno dopo il libro, statistiche solo lette, nessun metodo `:open` accanto a `.open` delle schermate) |
| sintassi | 47 file, 0 errori |

### Emulatore (profilo isolato, :79, colori attivi)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| Lettura | «Più letti · ultimi 7 giorni ›», «Questo mese · 7 libri ›», «Quest'anno · 15 libri ›», «Finiti nel 2026 ›» | `emu-D7-lettura-collegamenti` |
| Tocco sull'elenco dei 7 giorni | «Più letti», 7 giorni, 7 libri con posizione, tempo e pagine; «meno di 1 min» | `emu-D7-piuletti-7giorni` |
| Sempre, pagina 2 | 15 libri, «Pagina 1 di 3», frecce | `emu-D7-piuletti-sempre`, `emu-D7-piuletti-pagina2` |
| Tocco su Dune, chiusura del libro | il libro si apre; chiudendolo si torna a «Più letti» con lo stesso periodo | `emu-D7-piuletti-ritorno` (la pagina del libro non è fotografata: testo protetto) |
| Quest'anno da Lettura | 15 libri, come il totale di Lettura | `emu-D7-piuletti-anno` |
| Finiti nel 2026 senza libri finiti | icona, «Nessun libro finito nel 2026» e come si segna un libro finito | `emu-D7-finiti-vuoto` |
| Finiti con il registro di prova (3 voci scritte in `librimela_finished.lua` del profilo isolato) | 2026: Romeo and Juliet (30 novembre), Dune (14 marzo); scelta 2025: Prova-2col; Lettura «2 di 12» | `emu-D7-finiti-2026`, `emu-D7-finiti-2025` |
| LM-116 | `librimela_stats_aliases.lua` creato con l'alias del capitolo di One Piece presente nella cronologia | — |

Aggiornamento in-app 4.7.1 → 4.8.0 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.8.0 · Aggiornato» (`emu-D7-aggiorna-480-1`…`3`).

Errore trovato nell'emulatore e corretto prima della release: il tocco su una riga riapriva l'elenco invece del libro (metodo `BookList:open` sovrascritto dal costruttore `BookList.open`).

Non provato: tasto Indietro, Tascabile con un capitolo uscito dalla cronologia dopo la 4.8, bianco e nero, notte, Kindle reale.

## 4.8.1 — LM-111 colore spento o riacceso (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 307/307 |
| 4.0 (`test_standalone.lua`) | 913/913 (nuovi: `Glue.refreshCurrent` con schermata aperta, chiusa, in errore e assente; gestore `onColorRenderingUpdate` in `main.lua`; `Data.grayCover` con colore spento, acceso, copertina già grigia, nessuna copertina, copia fallita; cache della copertina della tendina per stato del colore) |
| sintassi | 47 file, 0 errori |

### Emulatore (profilo isolato, :79)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| Lettura aperta, menu dall'alto › ⚙ › Schermo › «Resa dei colori» spento | la parte di Lettura sotto il menu è già grigia; chiuso il menu, barre, calendario e scheda Altro in grigio e nero | `emu-D7-colore-lettura-menu`, `emu-D7-colore-lettura-grigio` |
| Libreria aperta, colore spento | ridisegno immediato: barre nere, copertine in grigio | `emu-D7-colore-libreria-menu`, `emu-D7-colore-libreria-grigio` |
| Home col colore spento, poi riacceso | copertine e anello in grigio; riacceso: copertine a colori, anello e barre arancio subito | `emu-D7-colore-home-grigio`, `emu-D7-colore-home-riacceso` |

Aggiornamento in-app 4.8.0 → 4.8.1 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.8.1 · Aggiornato» (`emu-D7-aggiorna-481-1`…`3`).

Non provato: tendina del libro col colore spento, Paperwhite (schermo in grigio, nessuna conversione attesa perché le copertine sono già in grigio), Kindle reale. Nell'emulatore il colore spento non sempre resta dopo un arresto forzato (impostazione non ancora salvata da KOReader).

## 4.8.2 — LM-129 titoli lunghi su due righe (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 307/307 |
| 4.0 (`test_standalone.lua`) | 918/918 (nuovi: `TMR.prepareTitle` con titolo lungo, scelta del chiamante, riduzione del carattere, barra propria, senza titolo, valore predefinito della classe; hook di `Menu.init` solo con il ridisegno acceso) |
| sintassi | 47 file, 0 errori |

### Emulatore (profilo isolato, :79)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| Menu dall'alto › Home › Impostazioni › Impostazioni cartella Home › Imposta cartella home › Scegli cartella | titolo intero su due righe «Premi a lungo sul nome della cartella per sceglierlo»; chiuso con ✕ senza scegliere | `emu-D7-selettore-cartelle-titolo` |

Aggiornamento in-app 4.8.1 → 4.8.2 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.8.2 · Aggiornato» (`emu-D7-aggiorna-482-1`…`3`).

Non provato: altre liste di KOReader con titoli lunghi, Kindle reale.

## 4.9.0 — Fase E, librerie grandi (07/12/2026)

### Misure su PC (WSL, LuaJIT di KOReader, cache del file system calda)

Libreria finta di file `.epub` vuoti in cartelle Autore/Serie (`~/koreader-dev/lm-bench/lib100…lib10000`), `Data.scanBooks` e `Data.arrange` chiamati da uno script fuori da KOReader con logger e impostazioni finti; mediana di 3 prove, in millisecondi.

| Documenti | Scansione | Titolo prima | Titolo dopo | Aggiunti dopo | Recenti dopo |
|---|---|---|---|---|---|
| 100 | 0,7 | 8 | 0,7 | — | — |
| 1000 | 6,7 | 129 | 7,5 | — | — |
| 3000 | 20 | 462 | 22 | — | — |
| 10000 | 72 | 1925 | 85 | 82 | 86 |

Prima della correzione anche «Aggiunti» e «Recenti» richiedevano circa 1,3 s a 10000 libri: il titolo si ricalcolava a ogni confronto. Il filtro «Libri» su 10000: 99,5 ms.

### Emulatore (profilo isolato, :79)

Cartella Home del profilo puntata per la prova a una cartella con un collegamento alla libreria finta da 10000 file, poi rimessa com'era (collegamento tolto).

| Prova | Esito (dal log) | Foto (`ui-audit/d7/`) |
|---|---|---|
| Apertura della Libreria | 10006 titoli (10000 file + 6 voci del fornitore di prova), 1668 pagine; scansione 89-113 ms, filtri e ordine 112-137 ms | `emu-E-libreria-10000-1` |
| Pagina 2, poi 3 | nessun nuovo ordinamento nel log | `emu-E-libreria-10000-2` |
| Copertine indicizzate dopo l'apertura | nessun nuovo ordinamento (ordine per titolo) | — |
| Ordine per autore | 493-581 ms (una lettura dei metadati per libro) | — |
| Ordine per titolo, filtro «Libri» | 116-133 ms | — |

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 307/307 |
| 4.0 (`test_standalone.lua`) | 926/926 (nuovi: chiavi del titolo, ordine per titolo e per data invariato, scaffale della Home invariato, limite 10000, tempi senza orologio, elenco riusato al cambio pagina e alle copertine) |
| sintassi | 47 file, 0 errori |

Aggiornamento in-app 4.8.2 → 4.9.0 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.9.0 · Aggiornato» (`emu-D7-aggiorna-490-1`…`3`).

Non provato: Kindle reale (i tempi si leggeranno dalle righe «LibriMela: Libreria» del `crash.log`), librerie oltre 10000 file, scheda SD o file system diversi da ext4 di WSL.

## 4.9.1 — LM-056-T2, LM-094, LM-106 stringhe inglesi di KOReader (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 307/307 |
| 4.0 (`test_standalone.lua`) | 933/933 (nuovi: voci aggiunte solo se mancano, traduzione di KOReader conservata, seconda installazione senza effetti, `%1` conservato, `uninstall` solo delle voci ancora nostre, altre lingue intatte, senza gettext nessun errore, chiamata in `main.lua` con `pcall`) |
| sintassi | 48 file, 0 errori |

### Emulatore (profilo isolato, :79, KOReader in italiano)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| Menu in alto della libreria, scheda della cartella | «Ignora gli articoli iniziali» | `emu-D7-traduzioni-libreria` |
| Romeo and Juliet › Controlli › Cerca nel libro | «Parole intere» | `emu-D7-traduzioni-ricerca` |
| Indice e annotazioni › ⋯ › Indice di KOReader › menu in alto a sinistra | «Voci per pagina: 14», «Dimensione carattere delle voci: 19», «Mostra i puntini guida» | `emu-D7-traduzioni-indice` |

Aggiornamento in-app 4.9.0 → 4.9.1 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.9.1 · Aggiornato» (`emu-D7-aggiorna-491-1`…`3`).

Non provato: «Mostra l'indice completo» (compare solo dopo una ricerca nell'indice), «Elementi lista di info per pagina», Kindle reale.

## 4.9.2 — ordine per autore con molti libri (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 307/307 |
| 4.0 (`test_standalone.lua`) | 937/937 (nuovi: ordine per autore con libri senza autore in fondo, autori letti una volta per libro anche se mancano, autore non testuale ignorato, memoria per apertura e svuotata con nuovi metadati) |
| sintassi | 48 file, 0 errori |

### Emulatore (profilo isolato, :79, libreria finta da 10000 file; cartella Home rimessa com'era dopo la prova)

| Prova | Esito (dal log) |
|---|---|
| Apertura della Libreria (ordine per titolo) | scansione 107 ms, filtri e ordine 132 ms |
| Ordina per › Autore | 569 ms (prima lettura degli autori) |
| Filtro «Libri» con l'ordine per autore | 114 ms (autori dalla memoria; prima della 4.9.2: 493-581 ms) |

Aggiornamento in-app 4.9.1 → 4.9.2 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.9.2 · Aggiornato» (`emu-D7-aggiorna-492-1`…`3`).

Non provato: Kindle reale; autore cambiato dalle informazioni del libro con la Libreria aperta (si aggiorna alla riapertura).

## 4.10.0 — richieste 7–12 di Tascabile, UI API 1.5 (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 310/310 (nuovi: cifre in stringa come numero, arancio dei token, `badge_outside` costruito e più grande) |
| 4.0 (`test_standalone.lua`) | 948/948 (nuovi: MINOR 5, `done` passato e riga da osservare, firma che cambia con lo stato, osservazione fermata alla chiusura, voce Tascabile assente/presente/impostazioni dirette, testo dei minuti con le soglie, `checked` nei fogli, token e `badge_outside` nel sorgente) |
| sintassi | 48 file, 0 errori |

### Emulatore (profilo isolato, :79, Tascabile 0.13.0 del profilo)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| Altro | «Tascabile E-Ink» nel gruppo Lettura, la schermata entra ancora senza scorrere | `emu-D7-altro-tascabile` |
| Altro › Tascabile E-Ink | si apre Tascabile con la scheda Esplora accesa | `emu-D7-altro-tascabile-aperto` |
| Home, pressione lunga sui minuti | finestra con le regole (5 secondi, 2 minuti, salvataggio alla chiusura o in sospensione) | `emu-D7-home-minuti-spiegazione` |

Aggiornamento in-app 4.9.2 → 4.10.0 dalla release pubblicata: «4.10.0 è disponibile (hai la 4.9.2)» con le note (confronto di versione a due cifre corretto), SHA-256 verificato, riavvio, «Installata 4.10.0 · Aggiornato» (`emu-D7-aggiorna-4100-1`…`3`).

Non provato nell'emulatore: richiesta 7 (Tascabile 0.13.0 del profilo non ha `onTascabileCheckUpdates`), `badge_outside`, `checked` e `highlight` disegnati da Tascabile (serve una sua versione che li usi); Kindle reale.

Prove della sessione di Tascabile (non mie), con Tascabile 0.20.0 da `main` (commit `9dfca0e`, non ancora pubblicata) e LibriMela 4.10.0 nell'emulatore, 07/12/2026:
- richiesta 7: «Controlla» chiama `done` e la riga si aggiorna subito;
- richiesta 8: con `onTascabileOpenSettings` la riga «Tascabile E-Ink» di Altro apre le Impostazioni Tascabile;
- richiesta 10: `highlight_on` e `colors.highlight` usati;
- richiesta 11: `count` e `badge_outside` usati sulle icone di LibriMela; il pulsante Download resta di Tascabile perché LibriMela non ha un'icona download;
- richiesta 12: nel foglio «Mostra» la spunta è quella di LibriMela.
Kindle: non provato.

## 4.10.1 — icona download (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 310/310 |
| 4.0 (`test_standalone.lua`) | 964/964 (nuovi: ogni icona delle azioni standard esiste come file, `download`/`offline` usano `lm-download`, l'SVG ha lo stile delle altre icone) |
| sintassi | 48 file, 0 errori |
| build | `lm-download.svg` nello zip completo e in quello di aggiornamento |

Anteprima dell'icona disegnata a parte (PIL, stesse coordinate dell'SVG): freccia e vassoio
proporzionati, distinta da `lm-update`. Non vista nell'emulatore dentro Tascabile: serve
Tascabile 0.20.0 o successiva, che il mio profilo non ha.

Aggiornamento in-app 4.10.0 → 4.10.1 dalla release pubblicata: «4.10.1 è disponibile (hai la 4.10.0)» con le note, SHA-256 verificato, riavvio, «Installata 4.10.1 · Aggiornato»; `lm-download.svg` presente nell'installazione (`emu-D7-aggiorna-4101-1`…`3`). Kindle: non provato.

Prova della sessione di Tascabile (non mia), Tascabile 0.20.1 pubblicata con LibriMela 4.10.1 nell'emulatore, 07/12/2026: con `iconFile("download")` il pulsante Download di Esplora e della Libreria di Tascabile è il `roundButton` di LibriMela con `count` e `badge_outside`; le righe e «Scarica» usano lo stesso `lm-download.svg`; senza `iconFile` resta l'icona di Tascabile. Entrambi gli ordini di aggiornamento provati con dati identici. Ho guardato il suo screenshot (`out/tascabile-iso/z00.png` nel WSL, 18:15): Esplora con l'icona download nel pulsante tondo e il disco «99+» fuori dall'icona. Kindle: non provato.

## 4.10.2 — Altro, Cronologia, Home (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 322/322 (nuovi: `authorsText`, `fitWords` con almeno due parole, `fitParts`, titolo su due righe nella card) |
| 4.0 (`test_standalone.lua`) | 979/979 (nuovi: layout di Altro, `fits`, vista scorrevole e ripiego senza ScrollableContainer; alias con file e capitolo, `aliasesByFile`, `providerName` da provider, da alias e mai indovinato) |
| sintassi | 48 file, 0 errori |

### Emulatore (profilo isolato, :79)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| Altro con 11 voci | l'ultima scheda finisce sopra la barra (righe da 48); «Aggiornamenti» si apre al tocco | `emu-D7-altro-fit` |
| Cronologia, capitolo di Tascabile 0.13.0 | «One Piece», «Capitolo 180» (dal provider) | `emu-D7-cronologia-tascabile` |
| Cronologia, associazione salvata (simulata su «Prova-2col», poi tolta) | «Serie di prova», «Capitolo 7» | `emu-D7-cronologia-alias` |
| Home | «Romeo and Juliet» su due righe, «William Shakespe…», «Libro» tolto per far posto | `emu-D7-home-troncamento` |

Non provato nell'emulatore: la vista scorrevole di Altro (lo schermo 1272×1696 non la richiede; c'è il test automatico).
Kindle: non provato.

Aggiornamento in-app 4.10.1 → 4.10.2 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.10.2 · Aggiornato» (`emu-D7-aggiorna-4102-1`…`3`).

## 4.10.3 — ricerca in Indice e annotazioni, stato del libro (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 322/322 |
| 4.0 (`test_standalone.lua`) | 996/996 (nuovi: `fold` con accenti e maiuscole, `matches` su più campi con buchi, `searchToc`, `searchItems`, `resultsLabel`, lente e «Nel libro» nella schermata; `setBookStatus` che tiene nota e valutazione, rifiuta «new» e le voci dei provider) |
| sintassi | 48 file, 0 errori |

### Emulatore (profilo isolato, :79)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| Indice e annotazioni | lente accanto al ⋯ | `emu-D7-annotazioni-lente` |
| Lente → «seppia» → Cerca | «1 risultato per «seppia»», solo «Seppia 4», «Mostra tutto ›» | `emu-D7-annotazioni-cerca-1`, `-2` |
| Scheda Note con la stessa ricerca | «Nessun risultato», pulsante «Cerca nel libro» | `emu-D7-annotazioni-cerca-3` |
| «Cerca nel libro» | ricerca di KOReader con «seppia» già scritto | `emu-D7-annotazioni-cerca-4` |
| Libreria › ⋯ di Dune › Stato… | spunta su «In lettura»; «In pausa» → riga «Libro · In pausa», avanzamento 25% invariato; rimesso «In lettura» | `emu-D7-libreria-stato-1…4` |
| Parità della Libreria | tabella in `LIBRARY_PARITY.md` | `emu-D7-libreria-parita`, `-manga`, `-serie-azioni` |

Il tasto Invio della tastiera fisica dell'emulatore scrive «1» invece di confermare: si è usato il pulsante «Cerca» della finestra.
Kindle: non provato.

Aggiornamento in-app 4.10.2 → 4.10.3 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.10.3 · Aggiornato» (`emu-D7-aggiorna-4103-1`…`3`).

## 4.10.4 — terminati dopo rinomina o spostamento (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 322/322 |
| 4.0 (`test_standalone.lua`) | 1007/1007 (nuovi: md5 salvato alla chiusura; libro rinominato → voce spostata con la data originale; riletto → tolto; `finishedKey`; `mergeFinished` per md5, per titolo e giorno con il vecchio file sparito, vecchio file ancora presente, giorno diverso, senza `exists`) |
| sintassi | 48 file, 0 errori |

### Emulatore (profilo isolato, :79, con la 4.10.4 installata dall'aggiornamento)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| Calibrazione segnato Terminato, aperto e chiuso | voce nel registro dei terminati con percorso, titolo e impronta (`md5`); data portata a mano al 01/12 per vederla restare | — |
| File manager di KOReader › pressione lunga › Rinomina → «CalibrazioneRinominata.epub» | KOReader sposta file e `.sdr` | `emu-D7-terminati-rinomina-1`, `-2` |
| Riaperto e chiuso con il nuovo nome | la voce passa al nuovo percorso, data 2026-12-01 tenuta, una sola voce | — |
| Altro › Statistiche di lettura › «Finiti nel 2026» | «2 di 12»; elenco con «Calibrazione Apple Books · Finito il 1 dicembre» una volta sola | `emu-D7-terminati-rinomina-3`, `-4` |

Spostamento in un'altra cartella: solo test automatici (stesso meccanismo dell'impronta). Kindle: non provato.

Nota sul profilo: il `settings.reader.lua` del profilo isolato (copiato a suo tempo da `kindle_us_lm4a`) aveva `home_dir` sulla cartella `Books` dell'altro profilo, quindi alcune prove precedenti hanno aperto quei libri. Ripristinato ciò che era certamente mio (data del riepilogo di Dune, `.sdr` di Calibrazione creata alle 19:26, spostata in un backup) e corretti i percorsi del profilo isolato verso i suoi `Books`; i file di Tascabile del profilo non sono stati toccati.

Aggiornamento in-app 4.10.3 → 4.10.4 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.10.4 · Aggiornato» (`emu-D7-aggiorna-4104-1`…`3`).

## 4.10.5 — finestre native residue, menu in italiano (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 322/322 |
| 4.0 (`test_standalone.lua`) | 1020/1020 (nuovi: `TextViewer` e `SkimToWidget` agganciati dopo `init`; `restyleWindow` su una finestra tipo TextViewer; `restyleToggle`, `findToggles`, `restyleBookStatus` con barra, recensione e stato; hook di `BookStatusWidget`; `setBookStatus` che aggiorna il registro dei terminati con titolo e md5, anche quando il registro fallisce; segnaposto %1 %2 %3 nelle traduzioni; nuove voci di `l10n.lua`) |
| sintassi | 48 file, 0 errori |

Le 77 stringhe tradotte sono state scelte confrontando le stringhe `_("…")` del sorgente di KOReader installato con il catalogo `l10n/it_IT/koreader.po`: ciascuna esiste nel sorgente e non ha traduzione nel catalogo (controllo con uno script, nessuna eccezione).

### Emulatore (profilo isolato, :79, codice di sviluppo)

| Prova | Esito | Foto (`ui-audit/d7/`) |
|---|---|---|
| ≡ › «Stato di lettura del libro» prima e dopo | barra nera su grigio arrotondata, recensione arrotondata grigia, stato segmentato con «Finito» in pillola nera | `emu-D7-nativo-stato-prima`, `-dopo` |
| Tocco su «In attesa», poi di nuovo «Finito» | la pillola nera si sposta, lo stato si salva | `emu-D7-nativo-stato-cambio` |
| Menu inferiore › Vai a › Scorri | cornice arrotondata grigia, pulsanti a pillola, barra arrotondata | `emu-D7-nativo-scorri` |
| Libreria › ⋯ › Informazioni sul libro › Descrizione | finestra di testo con cornice LibriMela | foto non salvata (testo dell'editore) |
| Menu in alto › ⋯ e «Esporta evidenziazioni e note» | voci in italiano | `emu-D7-nativo-menu-tradotto`, `-2` |
| Libreria › lente | finestra e campo di LibriMela, tastiera con cornice grigia | `emu-D7-nativo-ricerca-libreria` |
| Libreria › ⋯ › Stato… › In lettura su un libro terminato | tolto subito dal registro; «Finiti nel 2026» mostra solo Dune | `emu-D7-terminati-stato-lettura` |

Kindle: non provato.

Aggiornamento in-app 4.10.4 → 4.10.5 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.10.5 · Aggiornato» (`emu-D7-aggiorna-4105-1`…`3`).

## 4.10.6 — orizzontale, filtro «Scaricati», updater più sicuro (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 332/332 (nuovi: segmenti vuoti e «.» rifiutati, `isExtraFile`, `caFile`, ripristino non riuscito, solo styletweaks copiati, nota sulle copie non riuscite, `moduleNames` con lfs finto) |
| 4.0 (`test_standalone.lua`) | 1038/1038 (nuovi: `Nav.fitRows`, «saved» non offline, `R.onDevice`, filtri Scaricati/Solo offline/Preferiti, preferenza «Scaricati», wrapper esterno dopo disinstallazione e reinstallazione, `withStats` che chiude la connessione dopo un errore) |
| sintassi e globali | 48 file, 0 errori (`luacheck_syntax.py` ora rifiuta le assegnazioni a variabili globali, lette dal bytecode LuaJIT) |

### Emulatore (profilo isolato `lm-audit`, :79, Tascabile 0.22.1, gateway di prova su 8543)

| Prova | Esito | Foto (`ui-audit/g1/`) |
|---|---|---|
| Altro in orizzontale | nessuna barra nera, la pagina scorre | `emu-G1-altro-orizzontale-*` |
| Cerca in orizzontale con ricerche recenti | le recenti si fermano prima di «Altri posti dove cercare», la barra delle schede risponde | `emu-G1-cerca-orizzontale-prima`, `-dopo` |
| Esplora con Tascabile 0.22.1 | verticale e orizzontale corrette | `emu-G1-esplora-*-tascabile-0221` |
| C3 da Libreria (Alfa › Riprendi) | apre Alfa #3 p.2 anche se l'ultima lettura era Beta #5; al ritorno scheda serie con Libreria accesa, «indietro» torna alla Libreria | `emu-G1-c3-libreria-*` |
| C3 da Home (Beta › Riprendi) | apre Beta #5, al ritorno Home accesa | `emu-G1-c3-home-*` |
| LM-032 | i risultati di Tascabile aperti da Cerca lasciano accesa Cerca | `emu-G1-lm032-*` |
| LM-038b | «Controlla» di Tascabile esegue il controllo («Hai già l'ultima versione (0.22.1)») | `emu-G1-lm038b-*` |
| LM-055 / LM-014 | dopo aver scaricato Alfa, Download Manager e filtro «Scaricati» contano la stessa serie | `emu-G1-lm055-*`, `emu-G1-filtr*-scaricat*` |
| Updater con `verify=peer` | controllo su GitHub riuscito; con LuaJIT di KOReader il bundle `data/ca-bundle.crt` dà 200, una CA sbagliata «certificate verify failed» | — |

Kindle: non provato.

Aggiornamento in-app 4.10.5 → 4.10.6 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.10.6 · Aggiornato» (`emu-D7-aggiorna-4106-1`…`3`).

## 4.10.7 — nativa senza hook, persistenza e updater protetti (07/12/2026)

### Automatici

| Suite | Risultato |
|---|---|
| 3.x (`test_librimela.lua`) | 364/364 (nuovi: `Backup.copyChecked` e backup non segnato se incompleto; modalità nativa senza hook; `limitSink`, `isZip`, `checkEntries` con link, tipi speciali, duplicati, percorsi, dimensione, numero di voci; SimpleUI: modifiche successive dell'utente conservate, istantanea vecchia, store che fallisce o senza `setNoFlush`; Cover Browser `false` conservato e istantanea vecchia; `openStore` con file illeggibile, vuoto valido o assente, controlli su file veri) |
| 4.0 (`test_standalone.lua`) | 1039/1039 (nuovo: `Glue.installHooks`; il controllo sull'ordine di installazione legge la nuova lista) |
| sintassi e globali | 49 file, 0 errori |
| build | due build dello stesso commit danno ZIP identici (SHA-256 uguali); un file non tracciato non entra nel pacchetto; l'EPUB di calibrazione resta valido (`mimetype` primo, non compresso) |

### LuaJIT e librerie vere di KOReader (istanza isolata `lm-inst`, codice di sviluppo)

| Prova | Esito |
|---|---|
| `env.extract` sul pacchetto della release 4.10.6 | 113 file estratti |
| ZIP con un collegamento simbolico | rifiutato («Elemento non consentito»), nessun file scritto |
| tar.gz rinominato `.zip` | rifiutato («non è un archivio ZIP») |
| `env.request` all'API di GitHub con `verify=peer` | risposta valida, release v4.10.6 |
| download dell'asset con limite abbassato a 1000 byte | interrotto («Risposta troppo grande») |

Il timeout totale usa `socketutil.table_sink` di KOReader: provato solo con i test automatici (serve un server lento).

### Emulatore (profilo isolato `lm-audit`, :79)

| Prova | Esito | Foto (`ui-audit/g2/`) |
|---|---|---|
| Avvio con «Interfaccia nativa di KOReader» | file manager e menu in alto di KOReader senza scheda né stile LibriMela | `emu-G2-nativa-avvio`, `-nativa-menu` |
| LibriMela › Home e interfaccia › Home LibriMela (autonoma), senza riavvio | si apre la Home di LibriMela | `emu-G2-home-interfaccia`, `-autonoma-home` |
| Libro aperto dalla Home, tocco in alto | tendina di LibriMela | `emu-G2-autonoma-lettore-tendina` |

Kindle: non provato.

Aggiornamento in-app 4.10.6 → 4.10.7 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.10.7 · Aggiornato» (`emu-D7-aggiorna-4107-1`…`3`).

## G3 — prestazioni della Libreria (07/12/2026, `main` dopo la 4.10.7)

| Suite | Risultato |
|---|---|
| 3.x | 364/364 |
| 4.0 | 1044/1044 (nuovi: scansione oltre il limite di file, limite esatto, cartelle troppo profonde, separatore delle migliaia) |
| sintassi e globali | 49 file, 0 errori |
| luacheck 1.1.2 su `src` e `tools` | 0 avvisi |

Misure su PC (LuaJIT di KOReader, WSL): `PERFORMANCE_REPORT.md`. Emulatore, profilo isolato
`lm-audit`: Libreria con 12 000 file collegati per la prova, riga «Mostrati i primi 10 000 file…»
(`ui-audit/g3/emu-G3-libreria-12000.png`); collegamento tolto dopo la prova. Kindle: non misurato.

## 4.10.8 (07/12/2026, `main`)

| Suite | Risultato |
|---|---|
| 3.x | 368/368 (nuovi: ricerca dei font ricordata, nuova ricerca quando KOReader cambia l'elenco) |
| 4.x | 1051/1051 (nuovi: `Settings.standaloneSwitch` con i tre hook in tutti i modi, interruttore spento, plugin spento) |
| sintassi e globali | 49 file, 0 errori |
| luacheck 1.1.2 su `src` e `tools` | 0 avvisi |

### Emulatore (profilo isolato `lm-audit`, :79, codice di sviluppo)

| Prova | Esito | Foto (`ui-audit/g6/`) |
|---|---|---|
| Home dopo il memo dei font | titoli nel carattere serif, nessun errore nel log | — |
| X-18: menu inferiore › Testo › «Aumenta» | dimensione 22 → 22,5, pagina ridisegnata | `emu-G6-menu-inferiore-testo`, `-aumenta` |
| X-18: «Diminuisci» | 22,5 → 22 | `emu-G6-menu-inferiore-diminuisci` |
| X-18: ⋮ della regolazione fine | finestra «Dimensione Font» di KOReader con la cornice di LibriMela, «Chiudi» la chiude | `emu-G6-menu-inferiore-altre-opzioni` |

Kindle: non provato.

Aggiornamento in-app 4.10.7 → 4.10.8 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.10.8 · Aggiornato» (`emu-D7-aggiorna-4108-1`…`3`).

Dati prima e dopo l'aggiornamento (E-3), profilo di prova, con la release 4.10.7 pubblicata installata
nell'istanza e l'aggiornamento fatto dall'app:

| Controllo | Prima | Dopo |
|---|---|---|
| MD5 di 218 file: `koreader/settings`, `history.lua`, `koreader/data`, sidecar `.sdr` dei libri | — | 217 identici; cambiato solo `librimela.lua` (chiavi `last_update_check`, `last_start`, `update_last`, attese) |
| `statistics.sqlite3`: righe per tabella e somma delle durate | book 24, page_stat_data 391, numbers 1000, durata 16204 s | identico |
| Plugin | 4.10.7 | 4.10.8, con la 4.10.7 in `librimela.koplugin.old` |
| Pacchetti della CI | — | uguali byte per byte alla build locale |

### X-06: tendina dall'alto nelle finestre di Tascabile 0.22.1 (emulatore, 4.10.8)

| Finestra di Tascabile | Scorrimento dal bordo superiore | Tocco fuori dalla tendina |
|---|---|---|
| Esplora › Libreria di Tascabile | tendina di LibriMela (Wi-Fi, notte, aggiorna, spegni, luce, calore) | si chiude; la serie sotto il dito non si apre |
| Esplora › Novità | tendina (`ui-audit/g6/emu-G6-tendina-novita-tascabile`) | si chiude, Novità invariata |
| Esplora › Cronologia | tendina | si chiude, Cronologia invariata |

Le foto della Libreria e della Cronologia di Tascabile non sono nel repository perché mostrano
copertine di fumetti protetti. Prima erano già provate Esplora, Download e scheda della serie (`d61/`).

## 4.10.9 (07/12/2026, `main`)

Correzioni della revisione indipendente (G6): due agenti distinti, sicurezza e correttezza, sul
diff 4.10.5..4.10.8. Dettagli in `SECURITY_REVIEW.md` e `FINAL_AUDIT.md`.

| Suite | Risultato |
|---|---|
| 3.x | 394/394 (nuovi: estrazione con scrittura propria, `allowedUrl`, `purgeTree`, caratteri di controllo, cartelle nell'archivio, chiavi dei moduli SimpleUI, istantanee 4.10.6, copia incompleta rimossa) |
| 4.x | 1055/1055 (nuovi: limite di 10 000 file con cartelle vuote, cartelle profonde senza libri, budget di ricerca) |
| sintassi e globali | 49 file, 0 errori |
| luacheck 1.1.2 su `src` e `tools` | 0 avvisi |

### LuaJIT e librerie vere di KOReader 2026.07.2 (`upd_real2.sh`, istanza isolata)

| Prova | 4.10.8 | 4.10.9 |
|---|---|---|
| Pacchetto di aggiornamento 4.10.8 | 113 file | 113 file, contenuto identico a `unzip` |
| ZIP con link simbolico | rifiutato | rifiutato |
| tar rinominato `.zip` | rifiutato | rifiutato |
| tar «poliglotta» (inizia con `PK`, hard link con dati verso un file fuori) | estrazione fallita, file bersaglio intatto | rifiutato (nome con caratteri di controllo), file bersaglio intatto |
| `https://github.com:443@example.com/` | — | «Indirizzo non consentito» |
| API di GitHub con TLS verificato | — | risposta, release letta |
| Limite di dimensione durante il download | — | «Risposta troppo grande» |
| Pulizia di una cartella con un link annidato | — | albero rimosso, destinazione del link intatta |

Kindle: non provato.

Aggiornamento in-app 4.10.8 → 4.10.9 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.10.9 · Aggiornato» (`emu-D7-aggiorna-4109-1`…`3`).

Aggiornamento in-app 4.10.8 → 4.10.9 dalla release pubblicata (emulatore, profilo isolato): offerta
con le note, SHA-256 verificato, riavvio, «Installata 4.10.9 · Aggiornato»
(`emu-D7-aggiorna-4109-1`…`3`); poi «Controlla» con l'updater nuovo (controllo degli indirizzi con
`socket.url` vero): «LibriMela è aggiornato: versione 4.10.9»; Libreria con 24 titoli, nessun avviso.

| Controllo (E-3) | Prima | Dopo |
|---|---|---|
| MD5 di 218 file: `koreader/settings`, `history.lua`, `koreader/data`, sidecar `.sdr` | — | 217 identici; cambiato solo `librimela.lua` (controllo e stato dell'aggiornamento) |
| `statistics.sqlite3`: righe per tabella e somma delle durate | book 24, page_stat_data 391, numbers 1000, durata 16204 s | identico |
| Plugin | 4.10.8 | 4.10.9, con la 4.10.8 in `librimela.koplugin.old` |
| Pacchetti della CI | — | uguali byte per byte alla build locale |


## 4.10.10 (07/12/2026, `main`)

Riconciliazione finale con Tascabile-E-Ink 0.27.0. Correzioni nel solo repository di LibriMela.

| Suite | Risultato |
|---|---|
| 3.x | 394/394 (aggiornato: Content API MINOR 2) |
| 4.x | 1070/1070 (nuovi: `Library.gridFit` in orizzontale e in verticale, `Sheet.maxContentHeight` e scorrimento, ordinamento «Aggiornati» con `updated_time` e ripiego sulla data di aggiunta, una sola «Esplora» con Tascabile visto due volte, MINOR 2) |
| sintassi e globali | 48 file, 0 errori |
| luacheck 1.1.2 su `src` e `tools` | 0 avvisi |

### Emulatore (profilo isolato, 1696×1272 orizzontale, 300 dpi; Tascabile 0.27.0 dalla release pubblicata)

| Prova | Prima (4.10.9) | 4.10.10 | Foto |
|---|---|---|---|
| Segnalazione 14: Libreria, «Griglia 4» in orizzontale | riga di copertine più alta dello spazio, titoli sotto «Pagina 1 di N» | titoli sopra la paginazione | `emu-D7-land-griglia4` |
| «Ordina e filtra» in orizzontale | scheda più alta dello schermo, titolo e «Fine» fuori | scheda scorrevole, titolo e «Fine» visibili, si arriva ad «Azzera i filtri» | `emu-D7-land-filtri-1`, `-2` |
| Ordinamento «Aggiornati» | — | presente e selezionabile | `emu-D7-land-filtri-1` |
| Esplora con Tascabile 0.27.0 | — | una sola scheda «Esplora», Novità, Libreria di Tascabile, Cronologia e fonti | — |
| Errori Lua nel registro | — | nessuno | — |

Kindle: non provato.

Aggiornamento in-app 4.10.9 → 4.10.10 dalla release pubblicata: offerta con le note, SHA-256 verificato, riavvio, «Installata 4.10.10 · Aggiornato» (`emu-D7-aggiorna-41010-1`…`3`).

### Aggiornamenti nei due ordini con Tascabile (emulatore, profilo isolato, 08/12/2026)

Partenza per entrambi: LibriMela 4.10.9 e Tascabile 0.26.0 dalle release pubblicate (SHA-256
verificati). Nel frattempo Tascabile ha pubblicato la 0.28.0, che il suo updater ha offerto.

| Ordine | Passi | Esito | Foto |
|---|---|---|---|
| A | LibriMela 4.10.9 → 4.10.10 da Altro › Aggiornamenti, riavvio; poi Tascabile 0.26.0 → 0.28.0 dal suo updater (stessa schermata), riavvio | entrambi «Aggiornato»; nessun errore nel registro | `emu-D7-aggiorna-41010-1`…`3` |
| B | Tascabile 0.26.0 → 0.28.0, riavvio; poi LibriMela 4.10.9 → 4.10.10, riavvio | entrambi «Aggiornato»; nessun errore nel registro | `emu-D7-aggiorna-41010-b1`, `-b2` |

| Controllo (E-3) | A | B |
|---|---|---|
| MD5 di 220 file (`koreader/settings`, `history.lua`, `koreader/data`, sidecar `.sdr`) | cambiati solo `librimela.lua` e `tascabile/settings.lua` | cambiati solo `librimela.lua`, `tascabile/settings.lua` e la sua copia `.bak`; spariti `statistics.sqlite3-wal` e `-shm`, chiusi da SQLite alla chiusura normale |
| `statistics.sqlite3` (righe per tabella, somma delle durate) | identico | identico |
| Plugin | 4.10.10, con la 4.10.9 in `librimela.koplugin.old`; Tascabile 0.28.0 | uguale |

Con LibriMela 4.10.10 e Tascabile 0.28.0 insieme (verticale): «Aggiornati» ordina le serie; il menu
di una serie di Tascabile mostra «Segna tutto come letto» e la conferma con il titolo, il testo e il
pulsante «Segna» di Tascabile (annullata, nessun dato cambiato); una sola «Esplora». «File locali»
non è visibile: il profilo di prova non ha cartelle importate.

Kindle: non provato.
