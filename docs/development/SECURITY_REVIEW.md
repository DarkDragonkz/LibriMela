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
| S-01b | Reindirizzamento verso un altro server | non controllato | `Updater.HOSTS`: solo GitHub e i suoi host dei file | T |
| S-02 | Pacchetto non firmato | SHA-256 dalla stessa release | **invariato** (limite accettato, vedi sotto) | — |
| S-04 | File scritti fuori dal plugin | ogni `koreader/*` dello ZIP | solo `koreader/styletweaks/` oltre al plugin | T |
| S-05 | Collegamenti simbolici seguiti durante la pulizia | `purgeDir` li seguiva | rimossi senza seguirli | T |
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
| S-03 | Catena di build | action non fissate, token con scrittura | action fissate per commit, `persist-credentials: false`, build in sola lettura, pubblicazione in un job separato | CI |
| — | Build non riproducibile | orari e UUID variabili | orari fissi, UUID stabile, `create_system` fisso | due build uguali byte per byte; locale = CI dalla 4.10.8 |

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

Ricerca del 07/12/2026 nei file del repository e nei due ZIP della 4.10.7 di nomi utente, percorsi
del PC (`C:\Users\…`, `/mnt/c/Users`), token GitHub, chiavi private, `password =`, `api_key =`,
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
