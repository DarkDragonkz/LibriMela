# Sicurezza

## Versioni seguite

Si correggono solo le versioni più recenti della serie 4.x. Aggiorna da *Altro › Aggiornamenti*
prima di segnalare un problema.

## Come segnalare un problema di sicurezza

Non descrivere in pubblico un difetto che permette di installare codice non autorizzato, leggere
dati privati o danneggiare libri e impostazioni. Apri invece una
[segnalazione](https://github.com/DarkDragonkz/LibriMela/issues/new) con il solo titolo «Problema
di sicurezza: chiedo un contatto privato», senza dettagli: ti verrà indicato come inviarli. Poi
manda:

- versione di LibriMela e di KOReader, dispositivo;
- passi per riprodurre il problema;
- cosa ti aspettavi e cosa è successo.

Non allegare file con dati personali (impostazioni complete, statistiche, note). Se serve un
estratto di `crash.log`, togli prima percorsi e nomi che non vuoi rendere pubblici.

## Cosa fa LibriMela con la rete

LibriMela usa la rete solo per gli aggiornamenti, e solo con il Wi-Fi già acceso:

1. chiede a `api.github.com` l'ultima release di `DarkDragonkz/LibriMela`;
2. scarica `librimela-update-vX.Y.Z.zip` e il suo `.sha256` dalla stessa release.

Non invia dati personali, statistiche o elenchi di libri. Le integrazioni con altri plugin
(Tascabile, SimpleUI) avvengono dentro KOReader, senza rete.

## Protezioni dell'aggiornamento

| Rischio | Protezione |
|---|---|
| Server diverso da GitHub | si contattano solo `api.github.com`, `github.com` e gli host dei file di GitHub (`objects.githubusercontent.com`, `release-assets.githubusercontent.com`); un reindirizzamento altrove viene rifiutato |
| Connessione intercettata | HTTPS con verifica del certificato (`verify = "peer"`) sui certificati di sistema o su quelli di KOReader; senza certificati l'aggiornamento non parte |
| Pacchetto alterato durante il download | SHA-256 del pacchetto confrontato con il file `.sha256` della release |
| Versione più vecchia proposta come nuova | confronto semver: si offre solo una versione maggiore di quella installata |
| Download senza fine o troppo grande | timeout per blocco e totale (15 s / 120 s), limite di 25 MB durante il trasferimento |
| Archivio malevolo | solo ZIP veri; solo file e cartelle (niente collegamenti o file speciali); percorsi assoluti, `..` e duplicati rifiutati; al massimo 2000 voci e 64 MB estratti |
| File scritti fuori posto | si scrive solo in `plugins/librimela.koplugin/` e `styletweaks/`; i collegamenti simbolici trovati sul dispositivo vengono rimossi senza seguirli |
| Installazione interrotta | la versione precedente resta in `librimela.koplugin.old` e torna al suo posto se l'installazione non riesce |
| Pacchetto costruito in modo non riproducibile | build dai soli file nel repository, con orari fissi: lo stesso commit dà lo stesso ZIP |
| Catena di build | action di GitHub fissate per commit, token in sola lettura per la costruzione; solo il passo di pubblicazione può scrivere la release |

## Limiti noti

- **Nessuna firma crittografica del pacchetto.** Il file `.sha256` arriva dalla stessa release
  dello ZIP: protegge da un download corrotto, non da chi controlla l'account GitHub o la release.
  Una firma (per esempio Ed25519) richiede una chiave privata fuori dal repository e una verifica
  in Lua sul dispositivo; non è stata introdotta (vedi `docs/development/KNOWN_LIMITATIONS.md`).
- **Nome host del certificato.** Le LuaSec incluse in KOReader fino a 2026.07 verificano la catena
  del certificato ma non il nome host.
- **Hash dei pacchetti Python della CI.** La CI fissa la versione di `lupa`, non il suo hash.
- **Plugin di terze parti.** LibriMela gira con gli stessi permessi di ogni altro plugin di
  KOReader: non può proteggersi da un plugin malevolo installato sullo stesso dispositivo.

Revisione completa del 07/12/2026: `docs/archivio/SECURITY_REVIEW.md`.
