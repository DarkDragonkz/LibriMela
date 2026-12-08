# Revisione di sicurezza e persistenza (G4)

07/12/2026, codice di `main` dopo la 4.10.7. Riassunto per gli utenti in `SECURITY.md`; stato di
ogni voce in `FINALIZATION_MATRIX.md` §G4.

## Cosa si protegge

| Bene | Dove | Chi lo scrive |
|---|---|---|
| Libri e cartelle `.sdr` (avanzamento, note, segnalibri) | cartella dei libri | KOReader; LibriMela legge, e scrive solo tramite le API di KOReader quando l'utente lo chiede: stato di un libro («Stato…», come il file manager), segnalibro, nota o eliminazione dalla schermata Indice e annotazioni (metodi di `ReaderBookmark`) |
| `statistics.sqlite3` | `koreader/settings/` | KOReader; LibriMela lo apre e fa solo `SELECT` (`Data.withStats`, chiusura garantita) |
| Impostazioni di KOReader | `settings.reader.lua`, `gestures.lua`, `profiles.lua` | KOReader; LibriMela cambia singole chiavi su richiesta e ne fa copia prima (`librimela_backup/`) |
| Impostazioni di LibriMela | `librimela.lua`, `librimela_finished.lua`, `librimela_stats_aliases.lua` | LibriMela |
| Codice installato | `plugins/librimela.koplugin/`, `styletweaks/AppleBooks/` | updater di LibriMela |
| Dati di Tascabile e SimpleUI | i loro file | i rispettivi plugin; LibriMela usa solo le loro API pubbliche |

## Punti di ingresso

1. **Rete**: solo l'updater (API di GitHub e asset della release).
2. **Archivio scaricato**: estratto con `ffi/archiver` di KOReader.
3. **File del dispositivo**: impostazioni, sidecar, cartella dei libri (nomi di file arbitrari),
   database delle statistiche.
4. **Altri plugin**: Content Provider API e UI Integration API (codice nello stesso processo, con
   gli stessi permessi).

## Risultati

| ID | Rischio | Prima | Ora | Verifica |
|---|---|---|---|---|
| S-01 | TLS senza verifica del certificato | LuaSec con `verify="none"` | `verify="peer"`, CA di sistema o di KOReader; senza CA non si scarica | T; LuaJIT di KOReader: CA giusta → risposta, CA sbagliata → errore |
| S-01b | Reindirizzamento verso un altro server | non controllato | `Updater.HOSTS`: solo GitHub e i suoi host dei file; dalla 4.10.9 `Updater.allowedUrl` (SEC-002, sotto) | T; LuaJIT di KOReader (`https://github.com:443@example.com/` rifiutato) |
| S-02 | Pacchetto non firmato | SHA-256 dalla stessa release | **invariato** (limite accettato, vedi sotto) | — |
| S-04 | File scritti fuori dal plugin | ogni `koreader/*` dello ZIP | solo `koreader/styletweaks/` oltre al plugin | T |
| S-05 | Collegamenti simbolici seguiti durante la pulizia | `purgeDir` li seguiva | rimossi senza seguirli: in cima dalla 4.10.6, a ogni livello dalla 4.10.9 (SEC-003) | T; LuaJIT di KOReader (link annidato: albero rimosso, destinazione intatta) |
| S-06 | Installazione interrotta, nessun ritorno indietro | nessuna copia | `.old` conservato, ripristino controllato, errori come messaggi | T; E (4.10.5 → 4.10.6, 4.10.6 → 4.10.7) |
| S-07 | Download senza limiti | nessun limite | 25 MB durante il trasferimento, timeout 15 s per blocco e 120 s in tutto | T; LuaJIT di KOReader (limite abbassato: download interrotto) |
| S-08 | Archivio malevolo (zip bomb, link, file speciali, `..`, duplicati) | libarchive apriva ogni formato | solo ZIP (`PK\3\4`), solo file e cartelle, percorsi controllati, 2000 voci, 64 MB estratti, dimensione ricontrollata dopo l'estrazione | T; LuaJIT di KOReader (ZIP con link e tar rifiutati) |
| S-09 | Moduli di versioni diverse mescolati | possibile dopo un aggiornamento | `moduleNames` dal disco, ricaricati tutti | T |
| S-10 | «Ripristina la Home di prima» cancellava le modifiche successive in SimpleUI | ripristino di tutto | solo chiavi ancora uguali al valore applicato; istantanea dopo il `flush` | T |
| S-11 | Copia di sicurezza incompleta considerata buona | errori ignorati | `copyChecked` (errore o dimensione diversa = copia fallita), riprova al prossimo avvio; gesti non assegnati senza copia | T |
| S-12 | File di impostazioni illeggibile azzerato e reimportato dalla 2.x | possibile | `openSafe`: copia `.corrupt-<data>` prima di riscrivere, migrazione solo se il file non esiste | T (anche su file veri) |
| S-13 | Database delle statistiche lasciato aperto dopo un errore | possibile | chiusura in ogni caso | T |
| S-14 | Opzioni spente di Cover Browser perse al ripristino | `false` confuso con assente | istantanea con valori e assenti separati | T |
| S-15 | Percorsi personali nei file e file non tracciati nel pacchetto | presenti | rimossi; build solo da `git ls-files` | ricerca nel repository e negli ZIP (sotto) |
| S-03 | Catena di build | action non fissate, token con scrittura | action fissate per commit, `persist-credentials: false`, build in sola lettura, pubblicazione in un job separato | CI; i 4 SHA verificati il 07/12/2026 contro i tag upstream (checkout v4.4.0, setup-python v5.6.0, upload-artifact v4.6.2, download-artifact v4.3.0) |
| — | Build non riproducibile | orari e UUID variabili | orari fissi, UUID stabile, `create_system` fisso | due build uguali byte per byte; locale = CI dalla 4.10.8 |

## Revisione indipendente (G6, 07/12/2026)

Un agente di revisione separato, con il solo compito di cercare percorsi di attacco reali, ha
letto updater, build e CI della 4.10.8. Risultati e correzioni (4.10.9):

| ID | Gravità | Scoperta | Correzione | Verifica |
|---|---|---|---|---|
| SEC-001 | Bassa | Un tar che inizia con `PK` supera `isZip`; libarchive sceglie il formato tar e `extractToPath` (`archive_write_disk`) potrebbe seguire un hard link con dati verso un percorso assoluto. Richiede comunque una release GitHub compromessa (lo SHA-256 viene dalla stessa release) | `extractToMemory` e scrittura propria (`Updater.writeExtracted`): libarchive non scrive mai su disco; percorsi con caratteri di controllo e cartelle con nomi non sicuri rifiutati | T (6 test); LuaJIT di KOReader: il tar poliglotta è rifiutato, il file bersaglio resta intatto. Nella stessa prova anche la 4.10.8 lasciava intatto il bersaglio (estrazione fallita): l'attacco non è stato riprodotto, la correzione chiude comunque la strada |
| SEC-002 | Bassa | `hostOf` leggeva `https://github.com:443@evil.example/` come `github.com`, LuaSec come `evil.example` | `Updater.allowedUrl`: prima del primo `/` solo nome host e porta 443; con `socket.url.parse` deve risultare lo stesso host, senza userinfo | T (5 test); LuaJIT di KOReader (rifiutato) |
| SEC-003 | Bassa | `purgeDir` segue i link simbolici annidati nella cartella temporanea | `Updater.purgeTree`: elimina senza mai seguire un link, a ogni livello | T (4 test); LuaJIT di KOReader |
| SEC-004 | Informativa | Percorso personale in `tools/bench_library.lua` | percorso da argomento o `LM_BENCH_LIBS` | ricerca nel repository |
| SEC-005 | Informativa | SHA delle action da verificare | verificati contro i tag upstream | `gh api` |

## Persistenza: come si scrive

- I file di LibriMela passano da `LuaSettings` di KOReader, che tiene la versione precedente come
  `.old` e la rilegge se il file principale è rovinato.
- Un file che non si legge non viene sovrascritto alla cieca: prima se ne fa una copia
  `.corrupt-<data>` (una volta per sessione).
- Migrazioni: dalla 2.x (`applebooks_experience.lua`) solo quando `librimela.lua` non esiste;
  istantanee SimpleUI e Cover Browser con numero di versione (`v = 2`), le vecchie si leggono
  ancora.
- Ritorno indietro: `librimela.koplugin.old` dopo ogni aggiornamento; le versioni più vecchie
  ignorano le chiavi nuove.

## Dati personali e credenziali

Ricerca del 07/12/2026 nei file del repository, nei due ZIP della 4.10.7 e nell'archivio di revisione finale di nomi utente, percorsi
del PC (cartelle utente di Windows e di WSL), token GitHub, chiavi private, `password =`, `api_key =`,
indirizzi Gmail: nessun risultato, a parte l'indirizzo pubblico dell'autore di Libre Baskerville
nella sua licenza OFL (obbligatoria). I test usano percorsi finti (`/home/utente/Books`). Le prove
nell'emulatore usano un profilo isolato con libri di prova; il gateway personale di Tascabile non è
mai stato usato.

## Limiti accettati

- **S-02, nessuna firma.** Una firma Ed25519 richiede (1) una chiave privata custodita come segreto
  della CI dal proprietario del repository e (2) una verifica in Lua sul dispositivo. KOReader non
  espone nelle API verificate una funzione di verifica delle firme; una verifica Ed25519 scritta in
  Lua puro sarebbe codice crittografico nuovo, non provato e lento sul Kindle. Con HTTPS verificato,
  host consentiti e SHA-256 il rischio residuo è un account GitHub compromesso. Si riapre se
  KOReader offre una verifica di firma, o se il proprietario decide di gestire una chiave.
- **S-16, nome host.** Le LuaSec di KOReader fino a 2026.07 non lo verificano: limite di KOReader.
- **S-17, hash pip.** `lupa` è fissato per versione, non per hash; serve solo ai test.
- **Plugin nello stesso processo.** Un altro plugin può fare tutto ciò che fa LibriMela; le API di
  integrazione validano i dati ricevuti (tipi, testi, numeri) per non rompere l'interfaccia, non per
  difendersi da codice malevolo.

## Prove ancora da fare

Timeout totale con un server lento (solo test automatici); aggiornamento senza rete e con rete
instabile sul Kindle (K-03); verifica dei dati prima e dopo un aggiornamento: vedi E-3 in
`FINALIZATION_MATRIX.md` e `TEST_RESULTS.md`.
