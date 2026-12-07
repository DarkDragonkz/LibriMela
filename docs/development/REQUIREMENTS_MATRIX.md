# Matrice dei requisiti — revisione UI/UX definitiva (dalla 4.2.0)

Fonti: specifica «LIBRIMELA — DEFINITIVE UI/UX OVERHAUL, UNIFIED LIBRARY, INTEGRATION &
STABILIZATION» (07/12/2026), audit visivo `LibriMela_Visual_Audit` (FINDINGS, INDEX),
audit di Tascabile, mockup [`mockup/LibriMela_mockup_Colorsoft.png`](mockup/LibriMela_mockup_Colorsoft.png),
`NEXT_TASKS.md`.

Legenda della colonna **Verifica**:
- **T** = test automatici;
- **E** = emulatore (profilo isolato `lm-audit`, display :79);
- **K** = Kindle fisico.

«—» vuol dire non eseguita. Le foto dell'emulatore sono in [`ui-audit/d61/`](ui-audit/d61/) e, dalla fase D7, in [`ui-audit/d7/`](ui-audit/d7/). Nessuna voce è verificata sul Kindle finché l'utente non installa
la versione dall'updater integrato.

## Fase D6.1 — correzioni funzionali prioritarie (4.2.0)

| ID | Requisito | Stato | Versione | Verifica | Prova |
|---|---|---|---|---|---|
| P-002 / I-01 | Tendina dall'alto su ogni schermata, anche di Tascabile | fatto | 4.2.0 | T, E | `emu-D61-esplora-tendina`, `-download-tendina`, `-serie-tendina` |
| P-002b | Chiudere la tendina con un tocco fuori non attiva la riga sotto | fatto | 4.2.0 | T, E | `emu-D61-chiusura-esplora`, `-download-chiusa`, `-serie-chiusa` |
| P-004 | «Altro» uguale da ogni punto (anche da Tascabile) | fatto | 4.2.0 | T, E | `emu-D61-altro-da-esplora` |
| P-001 | La ✕ di Cerca svuota il campo | fatto | 4.2.0 | T, E | `emu-D61-cerca-svuotata` |
| LM-032a/b | Ricerca in Tascabile con il campo vuoto: chiede il testo e cerca **online** | fatto | 4.2.0 | T | — (E da rifare con rete) |
| LM-032 | Risultati di Tascabile aperti da Cerca con la scheda «Cerca» accesa | contratto pronto (`currentTab`), lato Tascabile | 4.2.0 | T | — |
| P-003 / LM-044b | Home del lettore → Home di LibriMela, mai il file manager nativo per sbaglio | fatto | 4.2.0 | T, E | `emu-D61-p003-*` |
| P-003b | `unhookHomeIcon` conserva gli override di altri plugin | fatto | 4.2.0 | T | — |
| LM-044 | «Impostazioni di KOReader» apre la scheda ⚙ | fatto | 4.2.0 | T, E | `emu-D61-impostazioni-ko` |
| LM-038 / I-02 | Centro aggiornamenti: schermata con LibriMela, Tascabile, KOReader, stato, ultimo controllo, errori | fatto | 4.2.0 | T, E | `emu-D61-aggiornamenti2` |
| LM-038b | Riga Tascabile: controlla davvero (se Tascabile lo offre) o apre Tascabile con una nota | fatto (ripiego), contratto per Tascabile | 4.2.0 | T, E | idem |
| LM-036 | Foglio alimentazione sopra la barra, nessun tocco «attraversa» | fatto | 4.2.0 | T, E | `emu-D61-alimentazione*` |

## Fase D6.2 — Libreria unificata e Content API (4.3.0–4.4.0)

| ID | Requisito | Stato |
|---|---|---|
| C-ACT | Azioni dichiarate dal fornitore: apri, riprendi, stato, letto/non letto, abbandonato, preferiti, raccolte, aggiungi/togli, scarica, offline, metadati, info, menu | fatto, Content API 1.1 (4.3.0); T, E con il fornitore di prova (`ui-audit/d62/`) |
| C-CAP | ID stabili (`uid`), capacità (`capabilities`), versione (`MINOR`), risultati asincroni (`done`), notifiche (`changed`), errori, conferme, compatibilità 1.0 | fatto (4.3.0); T, E |
| C-SRC | Distinguere salvato / scaricato / cache / importato / online (`storage`) | fatto (4.3.0); T, E |
| C-STA | Stato Terminato / In pausa e avanzamento dichiarati dal fornitore | fatto (4.3.0); T, E (`emu-D62-avanzamento-fornitore`) |
| LM-LIB | La Libreria non si ridisegnava dopo un `changed()` del fornitore (`listen()` mai chiamato) | corretto (4.3.0); T, E |
| LM-055 / LM-014 | Download Manager e Libreria con gli stessi conteggi; filtro Comics completo | lato Tascabile: proposta in `TASCABILE_INTEGRATION_HANDOFF.md` (serie scaricate fuori dalla libreria con `storage = "downloaded"`); LibriMela pronta |
| LM-015 | Elenco della Libreria più denso (mockup: 6–7 righe per pagina) | fatto (4.4.0): 6 righe per pagina; T, E (`ui-audit/d7/`) |

## Fase D7 — restyle secondo il mockup

| ID | Requisito | Stato |
|---|---|---|
| M-1 | Libreria: titolo serif, «N titoli», segmenti, pillole Recenti/Filtri/Raccolte, righe con fonte, stato, barra arancio e %, «Pagina X di Y», scheda attiva arancio | fatto (4.4.0); T, E (`emu-D7-libreria-prima` / `-dopo`) |
| M-2 | Indice e annotazioni: segmenti Indice/Segnalibri/Note/Evidenziazioni, schede con capitolo, pagina ed evidenziazione, «Esporta», «Torna alla lettura» | fatto (4.7.0): schermata `annotations.lua` al posto degli elenchi di KOReader (hook reversibile su `ReaderToc.onShowToc` e `ReaderBookmark.onShowBookmark`, interruttore `annotations_screen`), modello puro `annotations_model.lua`; Indice con il capitolo attuale in grassetto e «Capitolo attuale ›», schede con il testo nel colore dell'evidenziazione, nota, ⋯ (Vai, Aggiungi/Modifica la nota, Elimina), «Ordina ›», esportazione con il plugin di KOReader; elenchi nativi dal ⋯; T, E (`ui-audit/d7/emu-D7-annotazioni-*`) |
| M-3 | Cronologia: gruppi Oggi/Ieri, ora, avanzamento, ⋯ | fatto (4.6.0): schermata `standalone/history.lua` da Altro → Cronologia, modello puro `history_model.lua` (giorni, ore, pagine con l'intestazione ripetuta), filtri Tutti/Libri/Manga/Comics, menu ⋯ del titolo e della schermata, ritorno alla Cronologia dopo il libro; Cronologia nativa dal ⋯; T, E (`ui-audit/d7/emu-D7-cronologia-*`) |
| M-4 | Tendina inferiore: «Impostazioni di lettura» con ✕, riga di icone, schede segmentate, etichetta sopra e valore a destra, cursore arancio con A−/A+ | fatto (4.5.0): EPUB e PDF, giorno e notte; le schede troppo alte per lo schermo (PDF, fino a 8 opzioni) passano al formato compatto con il nome a sinistra; T, E (`ui-audit/d7/emu-D7-tendina-*`) |
| LM-073…077, LM-084d | Etichette del ConfigDialog non troncate | fatto (4.5.0): nome sopra il controllo a tutta larghezza, nomi italiani chiari (`CP.LABELS`); nel formato compatto dei PDF il nome può ancora accorciarsi; T, E |
| LM-064b | Cursore di Personalizza tema al posto giusto | fatto (4.7.1): il valore era giusto (0 sta a un terzo di una scala −50…100), ma sembrava sbagliato; i cursori di spaziatura e margini hanno ora un'origine a 0 (`UI.slider{ origin }`, `UI.sliderFill`): tacca sullo zero e riempimento dallo zero al valore, nessun riempimento a 0 %; T, E (`ui-audit/d7/emu-D7-personalizza-*`) |
| LM-008 / 027 / 118 | Notte: l'arancio resta arancio | fatto (4.4.0): `UI.paintHex`, colori cromatici pre-invertiti di notte; T, E (Home, Libreria, Lettura: `emu-D7-*-notte`) |
| LM-111 | Colore spento: ridisegno immediato delle copertine | fatto (4.8.1): `LibriMela:onColorRenderingUpdate` (evento del menu «Resa dei colori» di KOReader) → `Glue.refreshCurrent`; copertine RGB convertite in grigio 8 bit con il colore spento (`Data.grayCover`, anche nella tendina del libro, cache per stato del colore). Emulatore: sì, spento e riacceso (foto `ui-audit/d7/emu-D7-colore-*`); Kindle: no |
| LM-114 / 115 | Schermate «Più letti» e «Finiti quest'anno», scorrevoli e toccabili | fatto (4.8.0): `standalone/booklist.lua` + `booklist_model.lua`; da Lettura (elenco 7 giorni, Questo mese, Quest'anno, Finiti nel); periodi 7 giorni · Questo mese · Quest'anno · Sempre, anni dei finiti, pagine, tocco = apre il libro e si torna all'elenco. Emulatore: sì (foto `ui-audit/d7/emu-D7-piuletti-*`, `emu-D7-finiti-*`); Kindle: no |
| LM-116 / 110 | Capitoli di Tascabile associati alla serie nelle statistiche (senza modificare `statistics.sqlite3`) | fatto (4.8.0 statistiche, 4.10.2 Cronologia; vedi R-2 sotto): gli alias md5 → serie trovati nella cronologia sono salvati in `settings/librimela_stats_aliases.lua` e restano dopo che i capitoli escono dalla cronologia (provato nell'emulatore: alias di One Piece salvato). Limite: i capitoli usciti dalla cronologia prima della 4.8 non si possono ricostruire e restano «Senza titolo» |
| LM-113 | Anello dell'obiettivo aggiornato | analizzato (4.7.1): Home e Statistiche rileggono `statistics.sqlite3` a ogni apertura, senza cache; KOReader vi scrive il tempo di lettura alla chiusura del libro e in sospensione, con i suoi limiti per pagina. Nessun difetto riproducibile: da riprovare sul Kindle |
| LM-026 | Libreria vuota senza percorso grezzo | fatto (4.7.1): stato vuoto con icona, titolo e testo (`Data.emptyLibraryText`): «La Libreria è vuota» con il solo nome della cartella, ricerca e filtri con parole loro; T, E per la ricerca senza risultati (`emu-D7-libreria-nessun-risultato`); Libreria davvero vuota: solo test automatici |
| LM-007a | Primo avvio: testo che cita la Home | fatto (4.7.1): benvenuto riscritto per la 4.x (`LibriMela.welcomeText`): dove accendere la Home di LibriMela, menu in basso e tendina, configurazione consigliata; T; primo avvio con un profilo nuovo non provato nell'emulatore |
| LM-020, LM-129 | Titoli troncati (menu copertine di Tascabile: lato Tascabile; selettore cartelle) | LM-129 fatto (4.8.2): `TMR.prepareTitle` nell'hook di `Menu.init` attiva `title_multilines` di TitleBar (a capo solo se il titolo non ci sta; rispettate le scelte del chiamante). Emulatore: sì (`ui-audit/d7/emu-D7-selettore-cartelle-titolo`); Kindle: no. LM-020: menu di Tascabile, da fare nel suo repository (non modificato da qui) |
| LM-056-T2, LM-094, LM-106 | Stringhe inglesi di KOReader | fatto (4.9.1): `librimela/l10n.lua` aggiunge a `GetText.translation`, solo in italiano e solo se KOReader non ha una traduzione propria, 9 stringhe (ordinamento dei file, dialogo dell'indice, ricerca nel libro); `uninstall()` toglie solo le voci aggiunte. Emulatore: sì (`ui-audit/d7/emu-D7-traduzioni-libreria`, `-indice`, `-ricerca`); Kindle: no. Le lettere Q/W/E accanto alle liste dipendono dalla tastiera fisica dell'emulatore |

## Fase E — indice persistente e stabilità

| ID | Requisito | Stato |
|---|---|---|
| E-1 | Indice incrementale persistente (`Data.SCAN_MAX_FILES`, `SCAN_MAX_DEPTH`, `scanBooks`, `scanCached`, `extLookup`) | parziale (4.9.0): le misure (E-2) mostrano che la lettura della cartella non è il collo di bottiglia, l'ordinamento sì. Fatto: chiavi del titolo calcolate una volta (`Data.titleKeys`), limite da 3000 a 10000 file, elenco della Libreria riusato al cambio pagina e all'arrivo delle copertine, tempi nel log da 500 titoli. Ordine per autore: autori ricordati per apertura della Libreria (`Data.authorsMemo`, 4.9.2). Indice persistente su disco rinviato (D73) finché i tempi del Kindle non lo chiedono. Emulatore: sì (`ui-audit/d7/emu-E-libreria-10000-*`); Kindle: no |
| E-2 | Misure con 100 / 1000 / 3000 / 10000 documenti | fatto su PC ed emulatore (4.9.0, tabelle in `TEST_RESULTS.md` «4.9.0»); Kindle: no, i tempi si leggeranno dal `crash.log` |
| E-3 | Nessuna perdita di libri, avanzamento, note, segnalibri, statistiche | regola permanente, verificata a ogni release (aggiornamento in-app in emulatore) |

## Richiesta del 07/12/2026, dopo la verifica indipendente della 4.10.1 (4.10.2–4.10.5)

| ID | Requisito | Stato | Versione | Verifica | Prova |
|---|---|---|---|---|---|
| R-1 | Altro non va sotto la barra inferiore, anche nel ripiego | fatto: righe più basse quando serve (`More.LAYOUTS`), poi scorrimento (`ScrollableContainer`) se non basta | 4.10.2 | T, E (lo scorrimento: solo T) | `emu-D7-altro-fit` |
| R-2 | Capitoli di Tascabile nella Cronologia con il nome, non con l'identificativo | fatto: alias persistenti con file e capitolo (`Data.providerName`, `History:info`), anche con Tascabile spento | 4.10.2 | T, E | `emu-D7-cronologia-tascabile`, `-alias` |
| R-3 | Troncamento di titoli e autori nella Home | fatto: titolo su due righe nella scheda, «e altri» con più autori, taglio a parola intera (`W.fitWords`, `W.fitParts`) | 4.10.2 | T, E | `emu-D7-home-troncamento` |
| R-4 | Ricerca in Indice e annotazioni | fatto: lente, ricerca per titolo, testo, nota e capitolo, «Mostra tutto ›», «Cerca nel libro» | 4.10.3 | T, E | `emu-D7-annotazioni-lente`, `-cerca-1…4` |
| R-5 | Parità funzionale della Libreria unificata | verificata: tabella in `LIBRARY_PARITY.md`; aggiunto «Stato…» come nel file manager | 4.10.3 | T, E | `emu-D7-libreria-parita`, `-stato-1…4` |
| R-6 | Libri terminati riconosciuti dopo rinomina o spostamento | fatto: impronta `partial_md5_checksum` nel registro, voce spostata con la data originale, doppioni uniti; dalla 4.10.5 anche «Stato…» della Libreria aggiorna il registro | 4.10.4, 4.10.5 | T, E (rinomina dal file manager; lo spostamento solo T) | `emu-D7-terminati-rinomina-1…4`, `emu-D7-terminati-stato-lettura` |
| R-7 | Revisione delle interfacce native residue | fatto: `TextViewer`, «Scorri» (`SkimToWidget`), «Stato di lettura del libro» (`BookStatusWidget`); ricerca della Libreria verificata; 77 stringhe tradotte; eccezioni in `NATIVE_MENUS.md` | 4.10.5 | T, E | `emu-D7-nativo-*` |
| R-8 | `REQUIREMENTS_MATRIX.md` e `NEXT_TASKS.md` senza indicazioni obsolete | fatto: `NEXT_TASKS.md` riscritto con i soli aperti; questa sezione; «Prossimo task» del CHECKPOINT aggiornato | dopo 4.10.5 | — | — |

## Eccezioni e limiti noti

- **LM-128**: errori di rete non riproducibili nell'emulatore (resta online col Wi-Fi spento).
- **LM-101**: nessun dizionario nel profilo di prova.
- **Riga KOReader** del centro aggiornamenti: nell'emulatore non c'è OTA, quindi compare la nota
  «Aggiornamento integrato non disponibile su questo dispositivo». Sul Kindle è da provare.
- **Due «Esplora»**: visto solo con Tascabile caricato due volte; non riprodotto.
