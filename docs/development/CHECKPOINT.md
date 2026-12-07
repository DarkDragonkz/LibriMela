# CHECKPOINT — LibriMela 4

Aggiornato: 08/12/2026, riconciliazione finale con Tascabile E-Ink 0.28.0 (release 4.10.10), dopo la missione di finalizzazione (G1–G6). Documento riscritto in forma breve: il
racconto dettagliato delle fasi D1–D7, E e delle release 4.0–4.10 è in `CHANGELOG.md`,
`TEST_RESULTS.md`, `DECISIONS.md` e nella storia di git (versione lunga: `git show b77f69c:docs/development/CHECKPOINT.md`).

## Stato

| Voce | Valore |
|---|---|
| Branch | `main` (dal 07/12/2026 si lavora solo lì; `feature/librimela-4-standalone` unito e cancellato su richiesta dell'utente) |
| `main` | **alla 4.10.10** (tag sul commit `3ad6aff`, sviluppo direttamente su `main`). |
| Release GitHub | ultima «Latest» in `RELEASE_STATUS.md` (asset, SHA-256 verificati, aggiornamento in-app provato nell'emulatore) |
| Kindle Colorsoft | ultima installazione documentata sul dispositivo: 4.0.0-alpha.13 (07/12/2026, via MTP). Le versioni stabili si installano dall'updater integrato; nessuna è provata sul Kindle in questa missione |
| Tascabile E-Ink | repository separato, non modificato da qui. Provato con 0.28.0 (aggiornamenti dall'app nei due ordini, 4.10.10), 0.22.1 e 0.13.0 (`docs/08-matrice-compatibilita.md`); voci condivise riconciliate in `KNOWN_LIMITATIONS.md` §5 |
| Matrice della missione | `FINALIZATION_MATRIX.md`; resoconto finale in `FINAL_AUDIT.md` |
| Limiti ed eccezioni | `KNOWN_LIMITATIONS.md` (lista unica) |

`dist/` è ignorata da git: si rigenera con `python -I tools/build.py`.

## Architettura in breve

Dettagli in `ARCHITECTURE.md`.

- `main.lua`: avvio, menu di LibriMela, versione, installazione degli hook secondo il modo
  (`installStandaloneHooks`, `installClassHooks`, `installDrawer`).
- `librimela/standalone/`: Home autonoma (router, data, widgets, nav, home, library, insights,
  booklist, history, quick, glue, search, more, updates).
- Hook di classe reversibili, solo nel modo autonomo: `reader_tab.lua` (tendina),
  `touch_menu.lua` (menu, Indice, Segnalibri), `dialogs.lua` (finestre e icone),
  `config_panel.lua` (menu inferiore), `annotations.lua`. Sempre: `l10n.lua` (traduzioni).
- `librimela/content/registry.lua` e `librimela/integration/ui.lua`: API per Tascabile e altri
  plugin (`CONTENT_API.md`, `UI_API.md`).
- Persistenza: `settings.lua` (`openSafe`, `openStore`), `backup.lua`, registri
  `librimela_finished.lua` e `librimela_stats_aliases.lua`; `statistics.sqlite3` solo letto.
- Aggiornamenti: `updater.lua` (TLS, `allowedUrl`, SHA-256, limiti, controllo dello ZIP, estrazione in memoria, `purgeTree`, `.old`).

## Test

| Suite | Ultimo risultato |
|---|---|
| 3.x (`tools/test_librimela.lua`) | 394/394 |
| 4.x (`tools/test_standalone.lua`) | 1055/1055 |
| Sintassi e globali (`tools/luacheck_syntax.py`) | 49 file, 0 errori |
| luacheck 1.1.2 (`src`, `tools`, `.luacheckrc`) | 0 avvisi |
| CI | `ci.yml` e `release.yml` eseguono tutto quanto sopra |

Emulatore: profilo isolato `~/koreader-dev/lm-audit/kindle_us`, istanza `~/koreader-dev/lm-inst`,
display :79, foto in `ui-audit/` (cartelle per fase). Risultati in `TEST_RESULTS.md`.

## Prossimo task preciso

Missione di finalizzazione conclusa con la 4.10.9 (`FINAL_AUDIT.md`): revisione indipendente fatta
e corretta, report finali scritti, archivio `dist/LibriMela_Final_Review.zip` prodotto (non in git).
Prossimo passo: la prova sul Kindle dall'updater integrato, che fa l'utente; poi le correzioni che
ne escono, con release intermedie. Elenco ordinato in `NEXT_TASKS.md`.
