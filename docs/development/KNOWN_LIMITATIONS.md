# Limiti noti ed eccezioni accettate

Lista unica, aggiornata al 07/12/2026 (dopo la 4.10.7). Sostituisce gli elenchi che erano in
`NEXT_TASKS.md`, `REQUIREMENTS_MATRIX.md`, `NATIVE_MENUS.md` e `FINALIZATION_MATRIX.md`; quei
documenti ora rimandano qui. Ogni voce dice perché è accettata e cosa la farebbe riaprire.

## 1. Parti di KOReader che restano native

Scelta: LibriMela ridisegna cornici, titoli e pulsanti, ma non sostituisce widget che hanno una
logica propria complessa. Si riaprono solo su richiesta dell'utente.

| ID | Cosa resta di KOReader | Perché |
|---|---|---|
| EX-01 | Tasti della tastiera virtuale (la cornice è grigia) | layout e input sono di KOReader per ogni lingua |
| EX-02 | Contenuto grafico di «Mappa del libro» e «Navigatore di pagina» | disegno delle pagine interno al widget |
| EX-03 | Testo delle definizioni del dizionario | HTML del dizionario reso da KOReader |
| EX-04 | Vista a copertine delle raccolte (Cover Browser) | è il plugin Cover Browser |
| EX-05 | Caselle di spunta di «Cerca nel libro» | widget `CheckButton` con stato proprio |
| EX-06 | Icone di zoom dei PDF nel menu inferiore | icone dei comandi di KOReader |
| EX-07 | Icone per estendere o ridurre la selezione nel menu di un'evidenziazione | sono icone di funzione di KOReader (UI_AUDIT K02) |
| EX-08 | Note a piè di pagina (`FootnoteWidget`) e ordinamento (`SortWidget`) | non hanno una cornice da ridisegnare |
| EX-09 | Schermate di KOReader che altri plugin aprono senza passare da LibriMela | LibriMela non le conosce in anticipo |

## 2. Scelte di prodotto

| ID | Limite | Perché | Si riapre se |
|---|---|---|---|
| EX-15 | Nel menu ⋯ della Libreria non ci sono azioni che cancellano file (Elimina, Svuota cache) | regola «mai perdere libri»: si usano dal file manager di KOReader o da Tascabile, che chiedono conferma | l'utente lo chiede, con una conferma a due passi |
| EX-16 | Capitoli di Tascabile usciti dalla cronologia prima della 4.8.0 restano «Senza titolo» nelle statistiche | l'associazione capitolo → serie non era salvata; il database delle statistiche non si modifica | mai: il dato non esiste |
| EX-18 | ~~Cronologia nativa~~ | obsoleta dalla 4.6.0 (Cronologia di LibriMela) | — |
| L-01 | La Libreria legge al massimo 10 000 file e 8 livelli di cartelle | tempo e memoria su E-Ink; oltre il limite lo dice in una riga (dal G3) | i tempi del Kindle lo permettono (`PERFORMANCE_REPORT.md`) |
| L-02 | Nessun indice persistente della Libreria | non giustificato dalle misure su PC; rischio di elenchi vecchi | i tempi sul Kindle superano circa 1 s |
| L-03 | Interfaccia solo in italiano | progetto personale in italiano | richiesta di un'altra lingua |

## 3. Sicurezza degli aggiornamenti

| ID | Limite | Perché | Mitigazione |
|---|---|---|---|
| S-02 | Pacchetto senza firma crittografica; il `.sha256` viene dalla stessa release | una firma Ed25519 richiede una chiave privata custodita fuori dal repository e una verifica in Lua sul dispositivo (non c'è una libreria di firma nelle API di KOReader verificate) | HTTPS con certificato verificato, host consentiti, SHA-256, controllo dell'archivio, `.old` |
| S-16 | Il nome host del certificato non è verificato dalle LuaSec di KOReader fino a 2026.07 | limite di KOReader | catena verificata, host consentiti |
| S-17 | Hash dei pacchetti pip della CI non fissati (solo `lupa==2.8`) | `lupa` serve solo ai test, non entra nel pacchetto | action fissate per commit, token in sola lettura per la build |

## 4. Limiti delle prove

| ID | Cosa non è provato | Perché | Chi lo prova |
|---|---|---|---|
| K-01 | Le versioni stabili 4.x sul Kindle reale: l'ultima installazione documentata sul dispositivo è la 4.0.0-alpha.13 (07/12/2026); le correzioni 4.0.1 e 4.1.1 vengono dalle prove dell'utente su quella | l'utente installa le nuove versioni dall'updater integrato | utente |
| K-02 | Luce, calore e Wi-Fi veri (X-17); slider del calore sul Colorsoft | hardware non emulabile | utente |
| K-03 | Sospensione e ripresa, batteria, rete assente o lenta (LM-128, X-07 offline) | l'emulatore resta online e non sospende | utente |
| K-04 | Aggiornamento OTA di KOReader nella riga di *Altro › Aggiornamenti* | non c'è OTA nell'emulatore | utente |
| K-05 | Schermo in bianco e nero del Paperwhite | provata solo la risoluzione | utente con Paperwhite |
| K-06 | Altre lingue di KOReader, altri dispositivi (Kobo, PocketBook, Android) | fuori dal dispositivo di riferimento | — |
| K-07 | Tempi della Libreria sul Kindle; scansione «a freddo» vera | misure solo su PC, senza permessi di root per svuotare la cache | utente, dalle righe del log (`PERFORMANCE_REPORT.md`) |
| K-08 | Dizionario (LM-101) | nessun dizionario nel profilo di prova | utente |
| K-09 | Anello dell'obiettivo (LM-113) e Home dopo il riavvio (X-15) | segnalati sul Kindle, non riprodotti nell'emulatore | utente |
| K-10 | Timeout totale del download con un server lento | serve un server lento; provato solo nei test automatici | — |
| K-11 | Ripristino della Home di SimpleUI con SimpleUI vero nella 4.10 | provato con i test automatici | — |
| K-12 | Due «Esplora» nella barra | visto una volta con Tascabile caricato due volte, non riprodotto | — |

## 5. Dipendono da Tascabile E-Ink

LibriMela non modifica il repository di Tascabile. Proposte e contratti sono in
`TASCABILE_INTEGRATION_HANDOFF.md`.

| ID | Limite | Cosa servirebbe in Tascabile |
|---|---|---|
| T-01 (LM-020) | Titoli troncati nel menu copertine di Tascabile | correzione nel suo menu |
| T-02 | `describe()` di una serie con capitoli sul dispositivo non dichiara `owns` con `device = true` | dichiararlo, così «Sul dispositivo» la conta |
| T-03 | Lo stato «da leggere» (`plan`) non viene esportato | esportarlo come `Da leggere` |
| T-04 | Azioni «Segna come letto» ed «Elimina capitoli» non dichiarate | dichiararle (`mark_read`, azione con conferma) |
| T-05 | `updated_time` delle serie non fornito: l'ordine «Aggiornati» usa la data di aggiunta | fornirlo |
| T-06 | La sorgente locale non ha un nome leggibile nei filtri | un nome nella descrizione della sorgente |
| T-07 | Nei documenti di Tascabile la prova p46 (ritorno da Alfa, C3) è identica alla p42 | rifare la foto |

## 6. Codice

| ID | Limite | Perché |
|---|---|---|
| A-12 | `data.lua` e `main.lua` restano grandi | spezzarli senza test di caratterizzazione completi è rischioso; si fa a pezzi, quando si tocca quella parte |
| X-27 | Alcuni test controllano il testo del sorgente invece del comportamento | sostituiti man mano; restano dove il comportamento richiede KOReader vero |
