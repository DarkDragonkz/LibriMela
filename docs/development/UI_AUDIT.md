# Audit dell'interfaccia (D5, 07/12/2026; finestre di KOReader e API 1.3: 4.1.0)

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

Con la 4.1.0 (UI API MINOR 3, firme in `TASCABILE_INTEGRATION_HANDOFF.md`):
- `UI.row` con `subtitle` (seconda riga grigia 14 pt, riga 66 px) e interruttore;
- `UI.round` con contatore (disco nero, «99+» oltre 99);
- `UI.progress` (nera su `#D2D2D2`, estremi tondi), `UI.emptyState` (icona 48, titolo
  20 pt, testo grigio, pulsante a capsula), `UI.backButton` (chevron, bersaglio 48 px);
- icona nuova: `warning`.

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

### Finestre di KOReader aperte una per una (4.1.0)

Aperte nell'emulatore con il codice della 4.1.0, profilo isolato `lm-inst` (schermo :79,
nessun contatto con l'istanza di Tascabile su :87). Nel profilo è attiva
`virtual_keyboard_enabled`: sul PC KOReader nasconde la tastiera virtuale perché c'è
quella fisica; sul Kindle compare sempre. L'elenco delle reti Wi-Fi si apre con il plugin
di prova `tools/audit/lmprobe.koplugin` (reti finte), perché l'emulatore non ha
`wpa_supplicant`: la finestra è quella vera di KOReader, i dati no.

| ID | Finestra · file | Percorso | Problemi trovati | Intervento | Prio | Foto | Test | Stato |
|---|---|---|---|---|---|---|---|---|
| K01 | Dizionario · `dictquicklookup` (hook `dialogs.lua`) | pressione lunga su una parola | nessuno: cornice grigia arrotondata, titolo e pulsanti di LibriMela. Il profilo di prova non ha dizionari installati: il testo dice «Non ci sono dizionari abilitati» | — | — | A150 | 4.0: KOReader windows and icons (D4.8) | Verificato |
| K02 | Evidenziazione: menu · `ButtonDialog` | tocco su un'evidenziazione | la seconda riga usa le icone di KOReader per estendere/ridurre la selezione | nessuno: sono icone di funzione senza equivalente in LibriMela (vedi «Eccezioni») | P3 | A151, A152 | 4.0: KOReader windows and icons (D4.8) | Coerente |
| K03 | Nota · `InputDialog` a tutto schermo | evidenziazione › Note | nessuno: titolo, campo e pulsanti come le altre finestre; il bordo nero del campo segna il fuoco, come nelle altre finestre di LibriMela | — | — | A153 | 4.0: Inside KOReader's windows (D4.9) | Coerente |
| K04 | Note ed evidenziazioni · `ReaderBookmark` (hook `touch_menu.lua`) | menu a pillole › Segnalibri ed evidenziazioni | nessuno: titolo serif, righe di LibriMela; la «Q» è una scorciatoia dell'emulatore | — | — | A154 | 4.0: ToC and bookmarks (D4.10): colours | Verificato |
| K05 | Mappa del libro · `BookMapWidget` | tendina › Navigazione › Mappa del libro | titolo serif già messo dagli hook; il grafico (capitoli in riquadri neri, istogramma della lettura) è di KOReader | nessuno: vedi «Eccezioni» | P3 | A155 | — | Eccezione tecnica motivata |
| K06 | Navigatore di pagina · `PageBrowserWidget` | tendina › Navigazione › Navigatore di pagina | titolo serif già messo; miniature con bordo nero e pagina corrente a bordo spesso | nessuno: il bordo spesso è l'indicatore della pagina corrente (vedi «Eccezioni») | P3 | A156 | — | Eccezione tecnica motivata |
| K07 | Cronologia · nativa (CoverBrowser) | Altro › Cronologia | come S07 | nessuno | P3 | A157 | — | Eccezione tecnica motivata |
| K08 | Gestione estensioni · menu di KOReader | Impostazioni di KOReader › Strumenti › Altri strumenti › Gestione estensioni | nessuno: interruttori iOS di LibriMela. I doppioni «Simple UI» e «Tascabile» sono del profilo di prova (plugin installati due volte), non di LibriMela | — | — | A159 | 4.0: Top menu restyle (D4.7) | Verificato |
| K09 | Tendina con più pagine · `touch_menu.lua` | Impostazioni di KOReader › Strumenti | **l'ora «09:33 · Wi-Fi · 0%» copriva la freccia › di «Pagina 1 di 2»**: KOReader dà all'ora un terzo del piè di pagina e il testo di LibriMela era più largo | il testo si accorcia solo se non ci sta: senza «Wi-Fi», poi la sola ora; con una pagina sola usa anche la colonna centrale vuota (`TMR.footerSlot`) | P1 | B158, A158, A164, A169 | 4.0: Top menu footer (D4.10), 5 controlli nuovi | Ridisegnato |
| K10 | Reti Wi-Fi · `NetworkSetting` | Impostazioni › Rete › Connessione Wi-Fi (pressione lunga); in prova: plugin `lmprobe` | bordo nero spesso e angoli vivi: era l'unica finestra senza raggio, che `restyleWindow` non riconosceva | cornice grigia arrotondata con margine interno per gli angoli (`DL.restyleNetworkList`); righe a strisce, icone del segnale e barra delle pagine restano di KOReader | P2 | B160, A160 | 4.0: KOReader windows and icons (D4.8), 3 controlli nuovi | Ridisegnato |
| K11 | Password Wi-Fi e tastiera · `InputDialog` + `VirtualKeyboard` | tocco su una rete protetta | finestra già coerente; la tastiera aveva la cornice esterna nera (nessun colore impostato) | cornice della tastiera grigia (`DL.restyleKeyboard`, dopo ogni `addKeys`, così resta grigia anche cambiando livello); tasti, livelli e popup restano di KOReader. Provati: scrittura (4 caratteri mascherati) e maiuscole | P3 | B161, A161, A162 | 4.0: KOReader windows and icons (D4.8), 2 controlli nuovi | Ridisegnato |

### UI Integration API 1.3 nell'emulatore

Una schermata ospite costruita solo con l'API (plugin di prova, scheda Esplora accesa):
pulsante indietro, titolo grande, pulsanti tondi con contatore «3» e «99+», interruttore,
righe con sottotitolo e con interruttore, barre di avanzamento (con e senza percentuale),
stato di errore e stato vuoto. Provati anche i wrapper: `confirm` (avviso iOS con titolo
in grassetto), `input` (tastiera aperta) e `toast` (si chiude dopo 2 s). Il pulsante
indietro chiude l'ospite e torna ad Altro.

| Foto | Cosa mostra |
|---|---|
| A163 | `backButton`, `roundButton{ count }`, `switch`, `group` con `subtitle`/`switch`, `progressBar`, `errorState` |
| A165 | `confirm{ title, text, ok_label }` |
| A166 | `emptyState` con azione |
| A167 | `input{ title, text, hint }` con la tastiera virtuale |
| A168 | `toast` |

### Correzioni 4.1.1 (segnalazioni dal Kindle)

| ID | Schermata | Problema segnalato | Intervento | Foto | Stato |
|---|---|---|---|---|---|
| U01 | Avvio | chiudendo e riaprendo KOReader tornava la libreria nativa | aprire la Home salva la modalità; guardia d'avvio a 2 avvii di fila; «Ultimo avvio» nella diagnostica | A185 | Corretto (emulatore; causa sul Kindle non confermata) |
| U02 | Schermate di LibriMela | fuori dal libro la tendina dall'alto non c'era | menu in alto di KOReader con la tendina come prima scheda e le schede delle impostazioni accanto | A180, A181 | Ridisegnato |
| U03 | Statistiche | grigie anche in modalità a colori | scala arancione con `paintRectRGB32` quando `Screen:isColorEnabled()` | A182 | Ridisegnato |
| U04 | Altro | mancava il controllo degli aggiornamenti | voce «Aggiornamenti»: LibriMela, KOReader (OTA), Tascabile | A183, A184 | Ridisegnato |

### Non verificato in questo audit

Elenco onesto di quello che non è stato aperto, con la ragione:

| Area | Perché | Come verificarla |
|---|---|---|
| Interfaccia in inglese | le stringhe di LibriMela sono in italiano; KOReader in inglese cambia solo i menu nativi | lingua di KOReader in inglese nel profilo separato |
| Lettore di Tascabile (capitoli online) | serve la rete e il gateway; le credenziali vanno solo nel profilo di prova | profilo `lm-inst` con le credenziali copiate dal Kindle in sola lettura |
| Elenco reti Wi-Fi con reti vere, connessione | l'emulatore non ha `wpa_supplicant`: la finestra è stata aperta con reti finte (K10) | sul Kindle, Controlli › pressione lunga su Wi-Fi |
| Dizionario con un dizionario installato | il profilo di prova non ne ha | sul Kindle, con i dizionari dell'utente |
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
- **Mappa del libro (K05).** È un grafico: riquadri dei capitoli, istogramma dei tempi di
  lettura, segni delle evidenziazioni, numeri di pagina a lato. I tratti neri sono i dati
  stessi; schiarirli a `#BDBDBD` toglierebbe contrasto proprio dove l'E-Ink ne ha meno
  bisogno di perdere. LibriMela mette solo il titolo serif.
- **Navigatore di pagina (K06).** Le miniature sono pagine vere; il bordo spesso indica
  la pagina corrente e la barra in basso è il cursore per scorrere. Restano di KOReader.
- **Icone di estensione/riduzione della selezione (K02).** Sono quattro icone di funzione
  di KOReader (estendi a sinistra, riduci, …) senza equivalente nel set di LibriMela.
- **Tasti della tastiera virtuale (K11).** Disposizione, carattere monospaziato, popup dei
  tasti tenuti premuti e inversione al tocco sono di KOReader e cambiano per lingua; si
  ridisegna solo la cornice esterna.

## Riepilogo

| Stato | Schermate |
|---|---|
| Ridisegnato | S04, S05, S06, S08, S11, R03, R04, K09, K10, K11 |
| Verificato | S01, S02, S09, S10, R01, R02, R12, R13, R14, R15, R16, K01, K04, K08 |
| Coerente | S12, R05, R07, R08, R10, R11, K02, K03 |
| Parzialmente coerente | S03, R06, R09 |
| Eccezione tecnica motivata | S07, K05, K06, K07 |
| Non verificato | vedi sezione |

Test automatici al termine della D5: 3.x **282** passati, 4.0 **650** passati, sintassi 39
file senza errori. Al termine della 4.1.0: 3.x **288**, 4.0 **690**, sintassi 39 file.

Regressioni controllate nell'emulatore dopo le modifiche della 4.1.0: Home, Libreria,
Cerca, Altro, tendina del lettore (scheda libro, «09:52 · Wi-Fi · 0%» intero), foglio
Spegni e avviso «Sei sicuro di voler spegnere il dispositivo?».
