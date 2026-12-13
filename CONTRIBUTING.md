# Contribuire a LibriMela

Grazie dell'interesse. LibriMela è un plugin di KOReader scritto in Lua (LuaJIT). La lingua del
progetto è l'italiano: interfaccia, documenti, messaggi di commit.

## Segnalare un problema

Apri una [segnalazione](https://github.com/DarkDragonkz/LibriMela/issues/new/choose) con:

- versione di LibriMela (*LibriMela › Avanzate › Informazioni*) e di KOReader;
- dispositivo e orientamento;
- modo dell'interfaccia (Home LibriMela o interfaccia nativa);
- passi per riprodurre, cosa ti aspettavi, cosa è successo;
- se KOReader si chiude o compare un errore: le righe di `koreader/crash.log` che contengono
  «LibriMela», senza percorsi o nomi personali.

Non fotografare pagine di libri protetti da diritto d'autore: per mostrare una pagina usa il libro
di calibrazione (`opzionali/Calibrazione Apple Books.epub`). Per i problemi di sicurezza vedi
[SECURITY.md](SECURITY.md).

## Regole del progetto

- **Nessuna modifica al core di KOReader**, al firmware o al jailbreak. Si usano solo API di
  KOReader verificate nel suo sorgente.
- **Hook reversibili e idempotenti.** Le modifiche a classi di KOReader stanno in moduli con
  `install()` / `uninstall()`, sono in `pcall` e, se falliscono, lasciano il widget di KOReader.
  Con «Interfaccia nativa di KOReader» resta solo quello delle traduzioni (`l10n.lua`). Elenco in
  `docs/development/ARCHITECTURE.md`.
- **Dati dell'utente intoccabili.** Libri, avanzamento, note, segnalibri e `statistics.sqlite3`
  si leggono soltanto. I file di LibriMela si scrivono con `LuaSettings` di KOReader (che
  conserva la versione precedente come `.old`), e un file illeggibile si conserva come `.corrupt-<data>` prima di riscriverlo.
- **Niente dati inventati** nell'interfaccia: ogni numero viene da KOReader o dal plugin che lo
  fornisce.
- **E-Ink**: grigi neutri, nessuna animazione, nessuna sfocatura; il colore solo dove KOReader è a
  colori.
- **Altri plugin**: SimpleUI è un riferimento, non una dipendenza; Tascabile E-Ink è un progetto
  separato e comunica solo tramite `docs/development/UI_API.md` e `CONTENT_API.md`.

## Ambiente di sviluppo

Servono Python 3.12 (come la CI) e `lupa` (LuaJIT 2.1, la VM di KOReader, per i test):

```bash
pip install lupa==2.8
LUPA=$(python -c "import lupa,os;print(os.path.dirname(os.path.dirname(lupa.__file__)))")
python -I tools/run_tests.py "$LUPA" src/koreader/plugins/librimela.koplugin                     # test 3.x
python -I tools/run_tests.py "$LUPA" src/koreader/plugins/librimela.koplugin test_standalone.lua # test 4.x
python -I tools/luacheck_syntax.py "$LUPA" src                                                   # sintassi e globali
luacheck src tools                                                                               # analisi statica (.luacheckrc)
python -I tools/build.py                                                                         # dist/LibriMela-v<ver>.zip
```

La CI (`.github/workflows/ci.yml`) esegue gli stessi passi a ogni push e a ogni pull request.

Per provare l'interfaccia serve l'emulatore di KOReader (su Linux o WSL); usa sempre un profilo
separato dal tuo, con libri di prova.

## Pull request

- Una modifica per pull request, piccola e descritta in italiano.
- Test automatici per il comportamento nuovo o corretto; `luacheck` senza avvisi.
- Per le modifiche visibili: foto dall'emulatore, prima e dopo, con contenuti di prova.
- Scrivi dove è stata provata la modifica (test, emulatore, dispositivo): non indicare prove non
  eseguite.
- Aggiorna `CHANGELOG.md` se la modifica si vede sul dispositivo.

## Rilasci

Le release le pubblica solo il manutentore del repository, cioè chi ha i permessi di scrittura
su `main` e sui tag: chi contribuisce con una pull request non crea tag e non cambia versione.
Le release intermedie su `main` con la CI verde non aspettano un'approvazione per ogni tag: la
revisione si fa dopo, e una correzione è una versione nuova. Per pubblicare: versione in `_meta.lua`, `main.lua` e `tools/build.py`,
sezione in `CHANGELOG.md`, tag `vX.Y.Z`. Il workflow `release.yml` costruisce i pacchetti, li
verifica e li pubblica con i file `.sha256`. Un tag con «-» viene pubblicato come prerelease; per
renderlo «Latest»: `gh release edit vX.Y.Z --prerelease=false --latest`. Una release pubblicata non
si sovrascrive né si cancella: una correzione è una versione nuova.

Prima di un tag:
- lo ZIP costruito in locale ha lo stesso SHA-256 di quello della CI (build riproducibile). Va
  costruito da un clone con fine riga LF (per esempio in WSL): una copia di lavoro Windows con
  `core.autocrlf=true` dà un altro SHA-256;
- conservazione dei dati (E-3): aggiornamento dall'app nell'emulatore, poi confronto prima/dopo
  degli MD5 di `settings/`, `history.lua`, `data/` e delle cartelle `.sdr`, più righe per tabella e
  somma delle durate di `statistics.sqlite3`;
- versioni di KOReader (D83, stabili degli ultimi 12 mesi): aggiungere a
  `tools/koreader-versions.txt` ogni nuova stabile e togliere quelle oltre i 12 mesi, poi
  aggiornare il minimo in `main.lua`, `README.md`, `docs/06-installazione.md` e
  `docs/08-matrice-compatibilita.md`. Il job `koreader-hooks` della CI controlla su quelle
  versioni i metodi agganciati (`tools/koreader-hooks.txt`, rigenerato dai test con
  `LM_WRITE_HOOKS=1`);
- se cambia `updater.lua`: rifare con il `luajit` di KOReader i casi di regressione (ZIP con link
  simbolico, tar rinominato `.zip`, tar «poliglotta» che inizia con `PK`, URL con userinfo
  `https://github.com:443@…`, limite di dimensione durante il download, pulizia di una cartella
  con un link annidato). Gli script usati finora non sono nel repository.

## Licenza dei contributi

Contribuendo accetti che il tuo codice sia distribuito con la licenza del progetto,
GPL-3.0-or-later.
