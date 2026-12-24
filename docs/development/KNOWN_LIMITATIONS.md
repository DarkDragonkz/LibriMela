# Limiti noti ed eccezioni accettate

Lista unica, aggiornata all'08/12/2026 (4.10.10). Ogni voce dice perché è accettata e cosa la farebbe
riaprire.

## 1. Parti di KOReader che restano native

Scelta: LibriMela ridisegna cornici, titoli e pulsanti, ma non sostituisce widget che hanno una
logica propria complessa. Si riaprono solo su richiesta dell'utente.

| ID | Cosa resta di KOReader | Perché |
|---|---|---|
| EX-02 | Contenuto grafico di «Mappa del libro» e «Navigatore di pagina» (il titolo ora è di LibriMela) | disegno delle pagine interno al widget; da decidere con l'utente (4.11.0) |
| EX-04 | Vista a copertine delle raccolte (Cover Browser); i titoli sono di LibriMela | è il plugin Cover Browser; da decidere con l'utente (4.11.0) |
| EX-09 | Schermate di KOReader che altri plugin aprono senza passare da LibriMela | LibriMela non le conosce in anticipo |

Riaperte nella 4.11.0 (D98, richiesta dell'utente del 15/12/2026: «tutte»), ognuna con ritorno
all'aspetto di KOReader se qualcosa non va:

- EX-01: tasti della tastiera arrotondati (`DL.roundKeys`); lettere, lingue e input restano di
  KOReader. Non verificata nell'emulatore, che usa la tastiera fisica.
- EX-03: la parola cercata con le grazie (`DL.restyleDictWord`); le definizioni sono già nel
  carattere senza grazie di KOReader, lo stesso di LibriMela.
- EX-05: le caselle di spunta (`CheckMark`) disegnate come quelle di LibriMela, stessa misura.
- EX-06: icone di zoom dei PDF di LibriMela (`lm-zoom-*.svg`).
- EX-07: i pulsanti «◁▒▒ ▷☓▒ ▒☓◁ ▒▒▷» scritti in parole («‹ Inizio», «Inizio ›», «‹ Fine»,
  «Fine ›»).
- EX-08: la riga sopra le note a piè di pagina è già nera e spessa come quelle di LibriMela;
  `SortWidget` prende il titolo con le grazie e le caselle nuove.
- Lista Wi-Fi: icone del segnale di LibriMela (`lm-wifi-open-*`, `lm-wifi-secure-*`).

## 2. Scelte di prodotto

| ID | Limite | Perché | Si riapre se |
|---|---|---|---|
| EX-15 | Nel menu ⋯ della Libreria non ci sono azioni che spostano file o azzerano le impostazioni del libro (rinomina, sposta, Svuota cache, Reset): si fanno da «Mostra nella cartella». «Elimina…» c'è dalla 4.10.16 (D87), con la conferma di KOReader; «Da leggere» è solo uno stato | regola «mai perdere libri»: si usano dal file manager di KOReader o da Tascabile, che chiedono conferma | l'utente lo chiede, con una conferma a due passi |
| EX-16 | Capitoli di Tascabile usciti dalla cronologia prima della 4.8.0 restano «Senza titolo» nelle statistiche | l'associazione capitolo → serie non era salvata; il database delle statistiche non si modifica | mai: il dato non esiste |
| EX-18 | ~~Cronologia nativa~~ | obsoleta dalla 4.6.0 (Cronologia di LibriMela) | — |
| L-01 | La Libreria legge al massimo 10 000 file e 8 livelli di cartelle | tempo e memoria su E-Ink; oltre il limite lo dice in una riga (dal G3) | i tempi del Kindle lo permettono (K-07) |
| L-02 | Nessun indice persistente della Libreria | non giustificato dalle misure su PC (D73); non eviterebbe la lettura delle cartelle, perché i libri arrivano anche via USB o Calibre con KOReader chiuso; un indice guasto o indietro nasconderebbe libri | i tempi sul Kindle (K-07) superano circa 1 s |
| L-03 | Interfaccia solo in italiano | progetto personale in italiano | richiesta di un'altra lingua |
| L-04 | Chi usava SimpleUI può avere ancora `start_with = "homescreen_simpleui"` in `settings.reader.lua`; LibriMela non lo tocca | KOReader (2026.07.2, letto in `reader.lua` e `filemanagermenu.lua`) tratta un valore sconosciuto come «filemanager»: all'avvio apre il file manager e LibriMela mostra la sua Home, senza errori (provato il 13/12/2026 sulla copia del Kindle, avvio senza percorso come sul Kindle). Unico effetto: in Impostazioni › Avvia con il titolo dice «file browser» ma nessuna voce è spuntata; sceglierne una lo sistema | KOReader cambia la lettura di `start_with` e il valore dà un errore o un ripiego diverso |
| L-05 | «Correzione colori» riconosce il colore con prudenza (dalla 4.10.34, scelta dell'utente «Semplificare» dopo la revisione della 4.10.33): nel dubbio una pagina è in bianco e nero. È a colori con un colore vivo, lontano da ogni carta possibile, o con due tinte di tonalità lontane (da 60° a 120° secondo la tinta), su almeno il 3 % dei punti; si giudica la pagina sullo schermo senza il 4 % di ogni bordo. Casi noti (revisione della 4.10.34), tutti con lo stesso rimedio per libro, «Questo libro» nel menu della Correzione colori: **grigi invece che a colori** (rimedio «Questo libro: a colori»): i fondi di un solo colore chiaro (pastello menta, lavanda, rosa, pesca, crema, limone, azzurrino), anche su una parte della pagina; i fumetti con i colori di una sola famiglia di tinte (manga digitali in tinte calde: pelle, beige, marroni; tinte fredde chiare; fumetti d'epoca dai colori smorzati); il poco colore, sotto circa il 3 % dei punti (un titolo rosso da solo, un timbro), che vicino al limite può cambiare verdetto con lo zoom; le linee e il testo colorati di 1-2 px. **A colori invece che grigi** (rimedio «Questo libro: bianco e nero»), con un lampo a ogni pagina a Media e a Forte: le carte azzurre o verdi sature, per esempio (190,210,250) o (185,225,185) (D1; rosate e gialle restano grigie anche molto sature); un bordo colorato più largo del 6-8 % del lato (tappetino, nastro adesivo, cartellino dei colori nella scansione; un nastro di calibrazione fino al 4 % non conta) (D5); i canali di colore disallineati di 0,5 px o più in una scansione in bianco e nero (T4). **Vista continua:** in un libro che alterna pagine a colori e grigie quasi ogni schermata cambia verdetto e saturazione, e KOReader ridisegna le pagine visibili: nella simulazione 15 rendering contro 8 a Spenta (vista a pagina 11 contro 8) (D7); «Questo libro» lo evita. Con i colori cambiati a mano in KOReader la voce dice «Questo libro: colori scelti a mano» e LibriMela lascia il libro com'è; scegliendo una delle tre voci glielo si ridà (dalla 4.10.35) | sui pixel una pagina con un solo colore chiaro e una scansione su carta tinta (seppia, invecchiata, azzurrina, rosata) sono uguali; la regola prudente sceglie il bianco e nero, così le carte tinte, anche con le bande bianche dello zoom «Pagina intera», i bordi dello scanner o la polvere, non fanno lampi (revisione della 4.10.33, T1-T3). Allargare le soglie per i casi «a colori invece che grigi» farebbe perdere colori veri (un fondo azzurro (150,200,240) deve restare a colori); tenere la saturazione fissa in vista continua darebbe la saturazione a colori anche alle carte tinte | prove sul Colorsoft con manga e fumetti veri che mostrano questi casi spesso; «Questo libro» per quelli che restano |

## 3. Sicurezza degli aggiornamenti

| ID | Limite | Perché | Mitigazione |
|---|---|---|---|
| S-02 | Pacchetto senza firma crittografica; il `.sha256` viene dalla stessa release | una firma Ed25519 richiede una chiave privata custodita fuori dal repository e una verifica in Lua sul dispositivo (non c'è una libreria di firma nelle API di KOReader verificate) | HTTPS con certificato verificato, host consentiti, SHA-256, controllo dell'archivio, `.old`. Si riapre se KOReader offre una verifica di firma o se il proprietario decide di custodire una chiave |
| S-16 | Il nome host del certificato non è verificato dalle LuaSec di KOReader fino a 2026.07 | limite di KOReader | catena verificata, host consentiti |
| S-17 | Hash dei pacchetti pip della CI non fissati (solo `lupa==2.8`) | `lupa` serve solo ai test, non entra nel pacchetto | action fissate per commit, token in sola lettura per la build |

## 4. Limiti delle prove

| ID | Cosa non è provato | Perché | Chi lo prova |
|---|---|---|---|
| K-01 | Quali versioni esatte sono state provate sul Kindle prima dell'08/12/2026 | l'utente le ha provate senza problemi da segnalare, ma le versioni non sono registrate; da ora in `CHECKPOINT.md`, «Prove sul Kindle» | utente |
| K-02 | Luce, calore e Wi-Fi veri (X-17); slider del calore sul Colorsoft | hardware non emulabile | utente |
| K-03 | Sospensione e ripresa, batteria, rete assente o lenta (LM-128, X-07 offline) | l'emulatore resta online e non sospende | utente |
| K-04 | Aggiornamento OTA di KOReader nella riga di *Altro › Aggiornamenti* | non c'è OTA nell'emulatore | utente |
| K-05 | Schermo in bianco e nero del Paperwhite | provata solo la risoluzione nell'emulatore; l'utente ha solo un Colorsoft. In parte si prova sul Colorsoft con Impostazioni › Schermo › «Resa dei colori» spenta: LibriMela disegna come in bianco e nero (`UI.colorOn` falso), ma il pannello resta quello del Colorsoft | utente, sul Colorsoft con i colori spenti (in parte) |
| K-06 | Altre lingue di KOReader, altri dispositivi (Kobo, PocketBook, Android) | fuori dal dispositivo di riferimento | — |
| K-07 | Tempi della Libreria sul Kindle; scansione «a freddo» vera | misure solo su PC, senza permessi di root per svuotare la cache | utente: aprire la Libreria due volte (la prima dopo un riavvio) e copiare da `koreader/crash.log` le righe «LibriMela: Libreria, scansione di N titoli in X ms» e «…filtri e ordine … in Y ms» (scritte da `Data.LOG_MIN_ITEMS` titoli in su) |
| K-08 | Dizionario (LM-101) | nessun dizionario nel profilo di prova | utente |
| K-09 | Anello dell'obiettivo (LM-113) e Home dopo il riavvio (X-15) | segnalati sul Kindle, non riprodotti nell'emulatore. Statistiche rilegge `statistics.sqlite3` a ogni apertura, la Home quando il file è cambiato (4.18.0); KOReader vi scrive il tempo di lettura alla chiusura del libro e in sospensione, con i suoi limiti per pagina | utente |
| K-10 | Timeout totale del download con un server lento | serve un server lento; provato solo nei test automatici | — |
| K-11 | Ripristino della Home di SimpleUI con SimpleUI vero nella 4.10 | chiuso: dal 13/12/2026 l'utente non usa più SimpleUI e la 4.10.23 ha tolto il modo SimpleUI e il ripristino (D89) | — |
| K-12 | Due «Esplora» nella barra (INV-060) | visto una volta con Tascabile caricato due volte; impossibile nel codice della 4.x (`Nav.tabs` inserisce «Esplora» una volta sola, test della 4.10.10), non riprodotto né da LibriMela né da Tascabile 0.28.0 | — |
| K-13 | Velocità sui Paperwhite (per esempio il profilo tipografico su un Paperwhite più vecchio, 4.10.19) | l'utente non ha un Paperwhite: provato solo nell'emulatore e nei test, che non riproducono la velocità del processore | — |
| K-14 | «Ripristina tutto» dopo un salto dalla 2.x alla 4.10.24 o successive | caso teorico: dalla 4.10.24 un `librimela.lua` nuovo non importa più le copie di `applebooks_experience.lua`, così «Ripristina tutto» riporta ai valori che la 2.x aveva lasciato in KOReader, non a quelli di prima della 2.x. Nessuna correzione prevista (D89) |

## 5. Voci condivise con Tascabile E-Ink (riconciliate con la 0.28.0)

LibriMela non modifica il repository di Tascabile. Riconciliazione finale dell'08/12/2026 tra
LibriMela 4.10.10 e Tascabile 0.28.0, controllata sul codice di entrambi (Tascabile letto da un
clone in sola lettura) e nell'emulatore. Contratti in `CONTENT_API.md` e `UI_API.md`. **Nessuna attività implementabile resta attribuita a uno dei due
progetti senza responsabile.**

| ID | Voce | Esito | Dove | Responsabile |
|---|---|---|---|---|
| T-01 (LM-020) | Titoli lunghi nel menu delle copertine | **Chiuso.** LibriMela manda a capo i titoli lunghi nel foglio d'azioni dalla 4.0.0-alpha.11 (`Actions.splitTitle`); Tascabile 0.28.0 ha tolto il suo taglio a 42 caratteri | Tascabile `ui/sheet.lua` (0.28.0) | — |
| T-02 | `describe()` delle serie scaricate fuori dalla Libreria | **Chiuso** in Tascabile 0.28.0: `describe(path)` usa `owns(…, { device = true })` come `owns` | Tascabile `ui/simpleui_library.lua` | — |
| T-03 | Stato «Da leggere» | **Chiuso; caso limite per scelta di Tascabile.** `plan` senza capitoli letti è esportato come `status = "unread"` («Da leggere»). Una serie già iniziata e poi segnata a mano «Da leggere» risulta «In lettura»: Tascabile assegna `plan` anche come stato predefinito quando si aggiunge una serie e non distingue la scelta esplicita. Se un giorno servisse, il contratto resta lo stesso: Tascabile esporta `status = "unread"` quando lo stato è stato scelto dall'utente (serve un dato suo); LibriMela non cambia | Tascabile `M.status` | Tascabile, non pianificato |
| T-04 | «Segna come letto» ed «Elimina capitoli» | **Chiuso.** Tascabile 0.28.0 dichiara `mark_read` e `mark_unread` (azioni standard) e `x_delete` (`destructive = true`, con conferma). LibriMela le mostra nel suo ordine e chiede la conferma solo se l'azione la dichiara (`confirm = { title, text, ok_label }`) o è distruttiva, con i testi di Tascabile (`Nav.runAction`). Dal commit 69c9d5b di Tascabile, per decisione dell'utente, «Segna tutto come letto/non letto» non dichiara più la conferma, quindi non la chiede nemmeno la Libreria di LibriMela; «Elimina capitoli scaricati» la tiene. Menu e conferma visti nell'emulatore con la 0.28.0 (azione annullata, non eseguita); il comportamento senza conferma non è stato visto nell'emulatore | Tascabile `item_actions`; LibriMela `registry.lua`, `nav.lua` | — |
| T-05 | Ordine «Aggiornati» | **Chiuso.** LibriMela 4.10.10 legge `updated_time` (Content API MINOR 2) e offre «Aggiornati», con la data di aggiunta quando manca; Tascabile 0.28.0 esporta `updated_time = entry.updated_at` | LibriMela `data.lua`; Tascabile `M.items` | — |
| T-06 | Nome della fonte locale | **Chiuso** in Tascabile 0.28.0: la fonte `local` si chiama «File locali». Non visto nell'emulatore (il profilo di prova non ha cartelle importate); coperto dai test di Tascabile | Tascabile `source_name` | — |
| T-07 | Documentazione della prova C3 (p46 = p42) | **Chiuso** da Tascabile (FIN-001, prova rifatta). C3 / INV-061 è provata nell'emulatore in entrambi i repository; resta il Kindle (K-12 e collaudo) | Tascabile `FINALIZATION_MATRIX.md` | — |
| Segn. 14 | Paginazione sopra i titoli della Libreria in orizzontale | **Chiuso** in LibriMela 4.10.10: era un difetto di LibriMela (una riga di copertine più alta dello spazio) | LibriMela `Library.gridFit` | — |
| INV-060 | Due «Esplora» | **Non riproducibile**: vedi K-12 | LibriMela `nav.lua` | — |
| INV-061 | Ritorno alla scheda della serie dopo «Riprendi» | **Chiuso (E)** in entrambi; resta la prova sul Kindle | — | utente (Kindle) |
| INV-059 | Testo lungo, scelta cartella, QR in LibriMela | **Chiuso per scelta**: LibriMela non offre questi mattoni (Tascabile usa i widget di KOReader) | — | — |
| I-03 | Filtri per fonte e griglia regolabile solo in Tascabile; ordini di Tascabile (`last_read`, `title`, `updated`, `added`, `unread`, `source`) | **Chiuso**: LibriMela ha il filtro «Fonte», la griglia 3/4/5 e un ordine equivalente per ognuno, tranne «non letti» e «fonte», coperti dai filtri «Stato» e «Fonte» | LibriMela `library.lua` | — |
| T-08 | Due lampi chiudendo un capitolo di Tascabile | **Chiuso su `main` di Tascabile** (57b68e9, 14/12/2026, non ancora rilasciato): riapre la pagina della serie con l'evento Show del FileManager, come LibriMela. Prima: (prova finale della 4.10.35, O2). Chiudendo un libro KOReader rinfresca il FileManager con un «full»; LibriMela (su `main` dal 14/12, nella prossima release) mostra la sua schermata con l'evento Show del FileManager, nello stesso disegno (un lampo solo, misurato nella simulazione: prima `full` GC16 + `flashui` GCC16, ora un `full`). Tascabile riapre la pagina della serie al tick dopo (`main.lua`, `state.reopen` con `UIManager:nextTick` nell'`init` del FileManager), quindi col capitolo restano due lampi; stessa correzione possibile da Tascabile | Tascabile `main.lua` | Tascabile |

## 6. Codice

| ID | Limite | Perché |
|---|---|---|
| A-12 | `data.lua` e `main.lua` restano grandi | spezzarli senza test di caratterizzazione completi è rischioso; si fa a pezzi, quando si tocca quella parte |
| X-27 | 41 controlli di `test_standalone.lua` cercano righe nel sorgente invece di provare il comportamento | sostituiti man mano; restano dove il comportamento richiede KOReader vero |
