# Audit dell'interfaccia (D5, 07/12/2026)

Inventario delle schermate raggiungibili con LibriMela in modalità standalone, confrontate
con i riferimenti iOS 26 di Apple Books forniti dall'utente (`../riferimenti-chat/`, fuori
dal repository). Per ogni schermata: dove si trova nel codice, come ci si arriva, cosa non
andava, cosa è stato fatto, le foto e i test.

## Come leggere questo documento

**Foto.** Tutte vengono dall'emulatore (KOReader `v2026.07.2`, profilo Kindle 1272×1696,
istanza separata `SEP=1` su schermo :79), ridotte al 50%:
- `ui-audit/before/emu-B…`: prima degli interventi (commit `d4b266e`, alpha.12);
- `ui-audit/after/emu-A…`: dopo;
- `ui-audit/comparisons/C…`: prima e dopo affiancati.

Nessuna foto viene dal Kindle reale.

**Stati.**

| Stato | Significato |
|---|---|
| Coerente | già allineata ai riferimenti, nessun intervento |
| Parzialmente coerente | allineata nell'insieme, con difetti minori annotati |
| Incoerente | aspetto o comportamento diverso dal resto |
| Ridisegnato | cambiata in questo lavoro, foto «dopo» presente |
| Verificato | controllata nell'emulatore dopo l'ultimo codice |
| Eccezione tecnica motivata | resta nativa di KOReader, per il motivo indicato |
| Non verificato | non aperta in questo audit |

**Priorità.** P1: si vede ogni giorno o fa sbagliare l'utente. P2: si vede spesso ma non
blocca. P3: dettaglio.

## Sistema di design (riassunto)

Riferimento completo: `docs/03-design-system.md`. In questo lavoro i pezzi delle schermate
con titolo grande sono diventati componenti condivisi (`standalone/widgets.lua`), offerti
anche agli altri plugin con la UI API MINOR 2:
- `W.largeTitle`: serif 40 pt grassetto, riga di 72 px;
- `W.groupCaption`: didascalia grigia 14 pt sopra un gruppo;
- `W.searchField`: capsula grigia `#EFEFEF` alta 52 px, lente a sinistra, ✕ a destra.

Si aggiungono:
- `UI.row` con icona (colonna di 30 px) e chevron;
- `Actions.show` con icone (colonna di 44 px);
- icone nuove: `chart`, `clock`, `folder`, `native`.

Colori invariati: inchiostro `#000`, testo secondario `#555`, riempimento `#EFEFEF`,
bordi `#BDBDBD`, filetti `#E2E2E2`. Niente ombre, sfocature o animazioni.

## Inventario

### Schermate di LibriMela

| ID | Schermata · file | Percorso | Problemi trovati | Intervento | Prio | Foto | Test | Stato |
|---|---|---|---|---|---|---|---|---|
| S01 | Home · `standalone/home.lua` | avvio, scheda Home | nessuno | — | — | B001, A001, A091 (notte) | 4.0: Home (D4.10), Data: Home shelves | Verificato |
| S02 | Libreria · `standalone/library.lua` | scheda Libreria | nessuno sulla griglia | — | — | B002, A002, A080 (Comics) | 4.0: Library (D4.3), Library (D4.10) | Verificato |
| S03 | Esplora · Tascabile (`tascabile/ui/librimela.lua`) | scheda Esplora | schede sans sottolineate invece del titolo grande; campo di ricerca rettangolare; lente doppia; fonti a tutta larghezza | mattoni nella UI API MINOR 2 e consegna in `TASCABILE_INTEGRATION_HANDOFF.md` (il repository di Tascabile non si tocca) | P1 | B003 | 4.0: Action sheet and UI Integration API (MINOR 2) | Parzialmente coerente |
| S04 | Cerca · `standalone/search.lua` (nuovo) | scheda Cerca | era la finestra di KOReader sopra la Libreria, con la scheda Libreria accesa | schermata vera: titolo, capsula, ricerche recenti, risultati con copertina, «Mostra tutti nella Libreria», altri posti dove cercare | P1 | B004, A004, A004b, C004 | 4.0: Nav: Cerca tab; Action sheet… (pushRecent, searchSummary) | Ridisegnato |
| S05 | Altro · `standalone/more.lua` (nuovo) | scheda Altro | foglio sopra la schermata precedente; righe senza icone; «Torna all'interfaccia nativa» senza conferma (un tocco cambiava tutta l'interfaccia) | schermata vera con gruppi Lettura / Dispositivo / KOReader, icone, chevron, versioni; conferma per l'interfaccia nativa | P1 | B005, A005, C005 | 4.0: Action sheet… (moreGroups, versionLine, conferma) | Ridisegnato |
| S06 | Statistiche · `standalone/insights.lua` | Home › anello, Altro › Statistiche | «Più letti» mostrava un codice esadecimale come titolo; da Altro la barra accendeva Home | «Senza titolo» per i nomi-codice; la barra accende la scheda di provenienza | P2 | B051, A051, A051b, C051 | 4.0: Statistics (D4.10) (isCodeTitle); Action sheet… (parentTab) | Ridisegnato |
| S07 | Cronologia · nativa (CoverBrowser) | Altro › Cronologia | mosaico nativo: bordi neri, barre di avanzamento native; lettere Q W E R T (scorciatoie solo dell'emulatore: il Colorsoft non ha tastiera) | nessuno: vedi «Eccezioni» | P3 | B052 | — | Eccezione tecnica motivata |
| S08 | Raccolte (foglio) · `standalone/nav.lua` | Altro › Raccolte | righe senza icone | icone (Preferiti: segnalibro, altre: raccolte, gestione: ingranaggio) | P3 | B053, A053, C053 | — (solo foto) | Ridisegnato |
| S09 | Spegni, riavvia, sospendi · `controls.lua` | Altro › Spegni | nessuno | — | — | B054, A054 | — (solo foto) | Verificato |
| S10 | Controlli (luce, Wi-Fi, notte) · `standalone/quick.lua` | Altro › Luce; barra di stato | nessuno; in notte leggibile | — | — | A090 | 4.0: Quick panel (D2) | Verificato |
| S11 | Azioni del libro (⋯) · `standalone/library.lua` | Libreria, pressione lunga | righe senza icone, diverse da Altro | icone (Apri, Informazioni, Preferiti, Raccolte, Categoria, Cartella) | P2 | B060, A060, C060 | 4.0: Action sheet… (icone) | Ridisegnato |
| S12 | Ordina e filtra · `standalone/library.lua` | Libreria › filtro | nessuno | — | — | B061 | 4.0: Data: library scan, filter, sort | Coerente |

### Lettore

| ID | Schermata · file | Percorso | Problemi trovati | Intervento | Prio | Foto | Test | Stato |
|---|---|---|---|---|---|---|---|---|
| R01 | Pagina EPUB | apri un libro | nessuno | — | — | B010, A093 (orizzontale) | — | Verificato |
| R02 | Barre del tocco centrale · `controls.lua` | tocco al centro | nessuno | — | — | B011, A071 (PDF), A082 (CBZ), A094 | 3.x: Reading controls | Verificato |
| R03 | Menu a pillole · `controls.lua` | ☰ in basso a destra | nei fumetti proponeva «Cerca nel libro» (non c'è testo); in orizzontale le pillole occupavano il 78% della larghezza (1323 px) | niente ricerca per CBZ/immagini; larghezza = 78% del lato corto | P2 | B012, A073 (PDF), A083 (CBZ), A095 | 3.x: Reading controls (comic, menu width) | Ridisegnato |
| R04 | Tendina, scheda libro · `reader_tab.lua` | tocco in alto | cornice esterna nera, le altre schede grigie | cornice grigia `#BDBDBD` (`TMR.restyleFrame`) | P2 | B020, A020, C020, A074 (PDF) | 4.0: Top menu restyle (D4.7) | Ridisegnato |
| R05 | Tendina, altre schede · `touch_menu.lua` | tendina › Indice, Impostazioni, Strumenti, Menu | nessuno | — | — | B021–B024 | 4.0: Top menu restyle (D4.7) | Coerente |
| R06 | Menu inferiore · `config_panel.lua` | tocco in basso | EPUB: nessuno. PDF: «Zoom a» e «Direzione» usano le icone sottili di KOReader in caselle grigie | nessuno (icone del motore PDF, non di LibriMela) | P3 | B030, A072 (PDF) | 4.0: Bottom menu (D4.4) | Parzialmente coerente |
| R07 | Indice · `touch_menu.lua` (ReaderToc) | pillola Indice | lettere Q W E R T dell'emulatore | — | — | B040 | 4.0: ToC and bookmarks (D4.10) | Coerente |
| R08 | Segnalibri · `touch_menu.lua` (ReaderBookmark) | pillola Segnalibri | nessuno | — | — | B041 | 4.0: ToC and bookmarks (D4.10) | Coerente |
| R09 | Cerca nel libro · nativa (InputDialog + CheckButton) | pillola Cerca | caselle di spunta quadrate native; «Whole words» non tradotto (manca nella traduzione italiana di KOReader) | nessuno: vedi «Eccezioni» | P3 | B042 | — | Parzialmente coerente |
| R10 | Vai a · `dialogs.lua` | pulsante # | nessuno | — | — | B043 | 4.0: KOReader windows and icons (D4.8) | Coerente |
| R11 | Temi e impostazioni, Personalizza tema · `panel.lua` | pillola Temi | nessuno (già vicini ai riferimenti `c59981_20261205T1824_*`) | — | — | aperte in sessione, foto non conservate | 3.x: Temi e impostazioni, Personalizza tema | Coerente |
| R12 | PDF · `controls.lua`, `reader_tab.lua` | Libreria › Prova-2col | nessuno oltre R06 | — | — | A070–A074 | — | Verificato |
| R13 | CBZ · `comics.lua` | Libreria › Comics | vedi R03 | — | — | A081–A083 | 3.x: Comics: Aa panel, Status bar in comics | Verificato |
| R14 | Modalità notte | Controlli › Notte | nessuno: le copertine non si invertono, i controlli restano leggibili | — | — | A090–A092 | — | Verificato |
| R15 | Orizzontale | menu › Ruota | vedi R03 | — | — | A093–A095 | — | Verificato |
| R16 | Paperwhite (1236×1648) | `W=1236 H=1648 SEP=1` | nessuno su Altro e Cerca (le altre schermate erano state controllate in D4.11) | — | — | A100, A101 | — | Verificato |

### Non verificato in questo audit

Elenco onesto di quello che non è stato aperto, con la ragione:

| Area | Perché | Come verificarla |
|---|---|---|
| Interfaccia in inglese | le stringhe di LibriMela sono in italiano; KOReader in inglese cambia solo i menu nativi | lingua di KOReader in inglese nel profilo separato |
| Lettore di Tascabile (capitoli online) | serve la rete e il gateway; le credenziali vanno solo nel profilo di prova | profilo `lm-inst` con le credenziali copiate dal Kindle in sola lettura |
| Tastiera, dizionario, evidenziazioni, mappa del libro, sfoglia pagine | finestre native di KOReader restilizzate da `dialogs.lua`, non aperte una per una | percorso manuale dal lettore |
| Gestione plugin, dialoghi di aggiornamento, Wi-Fi | — | Altro › Impostazioni di KOReader |
| Libreria vuota | il profilo di prova ha 19 titoli; controllata in D4.11 (alpha.12), non ripetuta | profilo nuovo senza libri |
| Kindle reale | per regola, il dispositivo si aggiorna solo con le Release | dopo la pubblicazione, con l'updater |

## Eccezioni motivate

- **Cronologia (S07).** È la cronologia di KOReader, con le sue funzioni: togliere voci,
  svuotare, vedere i file cancellati. La Libreria di LibriMela ha già l'ordine «Recenti»
  e la Home «Continua a leggere», ma non sostituisce queste funzioni. Ridisegnare il
  mosaico di CoverBrowser vorrebbe dire toccare un altro plugin. Resta nativa, con il
  titolo serif già messo dagli hook su `Menu`.
- **Cerca nel libro (R09).** Le caselle di spunta sono `CheckButton` di KOReader dentro
  `InputDialog`. Si potrebbero ridisegnare solo con un hook in più su una classe molto
  usata. «Whole words» va tradotto in KOReader, non in LibriMela.
- **Icone di zoom e direzione nei PDF (R06).** Le disegna il pannello di KOReader per i
  documenti a pagina fissa; LibriMela sostituisce solo la riga delle categorie.

## Riepilogo

| Stato | Schermate |
|---|---|
| Ridisegnato | S04, S05, S06, S08, S11, R03, R04 |
| Verificato | S01, S02, S09, S10, R01, R02, R12, R13, R14, R15, R16 |
| Coerente | S12, R05, R07, R08, R10, R11 |
| Parzialmente coerente | S03, R06, R09 |
| Eccezione tecnica motivata | S07 |
| Non verificato | vedi sezione |

Test automatici al termine: 3.x **282** passati, 4.0 **650** passati, sintassi 39 file
senza errori.
