# LibriMela — regole per gli assistenti

Lingua di lavoro: italiano. Plugin KOReader (Lua/LuaJIT), dispositivo di riferimento
Kindle Colorsoft (1272×1696, 300 dpi).

## Ripresa del lavoro

Leggere **prima**: `docs/development/CHECKPOINT.md`, `docs/development/NEXT_TASKS.md`,
poi `git diff` / `git log -5`. Non ripartire dall'analisi completa dei repository.
Architettura 4.0: `docs/development/ARCHITECTURE.md`; decisioni: `DECISIONS.md`.

## Regole permanenti

- Nessuna modifica a firmware, jailbreak o core di KOReader; hook solo reversibili e
  idempotenti (oggi: `fm.onHome` sull'istanza e la tendina `reader_tab.lua` su ReaderMenu/TouchMenu/ConfigDialog, con il menu inferiore
  di `config_panel.lua`, `touch_menu.lua` su TouchMenu/Menu/ReaderToc/ReaderBookmark e
  `dialogs.lua` su IconWidget e sulle finestre di KOReader (ButtonDialog, ConfirmBox…),
  vedi ARCHITECTURE.md e `docs/development/NATIVE_MENUS.md`).
- Mai perdere libri, avanzamento, note, segnalibri, statistiche, libreria di Tascabile.
- Solo API KOReader verificate nel sorgente; niente dati inventati nella UI.
- SimpleUI = riferimento, non dipendenza. Tascabile resta un repository indipendente.
- Widget nativi di KOReader; regole E-Ink (grigi neutri, niente blur/animazioni).
- **Git (dal 07/12/2026, dopo la PR #19):** si lavora solo su `main`. Il ramo
  `feature/librimela-4-standalone` è stato unito e cancellato su richiesta dell'utente (come
  `feature/librimela-content` di Tascabile). Commit piccoli su `main` e push automatico, senza
  chiedere. Niente force push né riscrittura della cronologia.
- Distinguere test automatici, emulatore e dispositivo reale; non dichiarare test mai eseguiti.
- Aggiornare `CHECKPOINT.md` dopo ogni incremento.

## Comandi

```bash
LUPA=$(python -c "import lupa,os;print(os.path.dirname(os.path.dirname(lupa.__file__)))")
python -I tools/run_tests.py "$LUPA" src/koreader/plugins/librimela.koplugin                     # 3.x
python -I tools/run_tests.py "$LUPA" src/koreader/plugins/librimela.koplugin test_standalone.lua # 4.0
python -I tools/luacheck_syntax.py "$LUPA" src/koreader/plugins/librimela.koplugin
python -I tools/build.py                       # dist/LibriMela-v<ver>.zip
```

Emulatore (WSL `Ubuntu-24.04`, `~/koreader-dev`): `tools/emulatore.sh` (start, tap X Y,
shot NOME, errors, stop). Profilo di prova 4.0: `KINDLE=1 KINDLE_US=~/koreader-dev/kindle_us_lm4a
OUT=~/koreader-dev/out/lm4`. Attenzione: `stop` usa `pkill -f`, lanciarlo da solo.
