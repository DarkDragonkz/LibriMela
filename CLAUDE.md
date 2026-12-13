# LibriMela — regole per gli assistenti

Lingua di lavoro: italiano. Plugin KOReader (Lua/LuaJIT). Dispositivo di riferimento: Kindle
Colorsoft; obiettivo: tutti i Paperwhite e i Colorsoft (`docs/08-matrice-compatibilita.md`).

## Ripresa del lavoro

Leggere prima `docs/development/CHECKPOINT.md` e `NEXT_TASKS.md`, poi `git log -5`. Riferimenti, da
aprire quando servono: `ARCHITECTURE.md`, `DECISIONS.md`, `KNOWN_LIMITATIONS.md`, `NATIVE_MENUS.md`,
`UI_API.md` e `CONTENT_API.md` (contratti con Tascabile). `docs/archivio/` è storia: descrive lo
stato di allora, non il codice di oggi.

I documenti di `docs/development/` e questo file sono scritti per gli assistenti: si modificano
con la skill `writing-for-agents` (un fatto in un posto solo, niente copie di ciò che dicono codice
e configurazione).
Regole condivise con Tascabile, una skill per tema in `.claude/skills/`, ognuna uguale byte per
byte alla copia di Tascabile: `koreader-development` (basi, hook, versioni di KOReader, git),
`eink-ui-engineering` (stili, palette, refresh, bianco e nero), `luajit-performance` (memoria e
prestazioni), `koreader-plugin-integration` (contratti tra i due plugin), `koreader-data-integrity`
(dati dell'utente, statistiche, salvataggi), `koreader-emulator-testing` (emulatore, test, CI),
`koreader-release-engineering` (versioni, tag, updater).

## Regole permanenti

- Firmware, jailbreak e core di KOReader restano intatti; gli hook sono reversibili e idempotenti
  (elenco in `ARCHITECTURE.md` e `NATIVE_MENUS.md`).
- Libri, avanzamento, note, segnalibri, statistiche e libreria di Tascabile si conservano sempre.
- Solo API di KOReader verificate nel sorgente; la UI mostra solo dati reali.
- SimpleUI è un riferimento, non una dipendenza. Tascabile è un repository indipendente: da qui si
  legge soltanto.
- Widget nativi di KOReader; regole E-Ink: grigi neutri, nessun blur né animazione.
- Git: solo `main`, commit piccoli e push automatico senza chiedere; la cronologia pubblicata resta
  com'è (push normali). `git` si lancia solo da Windows, mai dentro WSL su `/mnt/c` o `/mnt/d`
  (per una build in WSL: `git archive` da Windows passato a `tar` in WSL).
- Release: meno release, che accumulano correzioni. Le release intermedie su `main` con la CI
  verde si pubblicano dopo i test senza chiedere un sì per ogni tag: la revisione la fa dopo la
  sessione coordinatrice. Il lavoro solo sui documenti non ha tag. Procedura: `CONTRIBUTING.md`.
- Ogni prova dice dove è stata fatta: test automatici, emulatore o Kindle. Le prove sul Kindle le
  fa l'utente e le comunica in chat: registrarle in `CHECKPOINT.md`, «Prove sul Kindle».
- Aggiornare `CHECKPOINT.md` dopo ogni incremento.

## Comandi

```bash
LUPA=$(python -c "import lupa,os;print(os.path.dirname(os.path.dirname(lupa.__file__)))")
python -I tools/run_tests.py "$LUPA" src/koreader/plugins/librimela.koplugin                     # 3.x
python -I tools/run_tests.py "$LUPA" src/koreader/plugins/librimela.koplugin test_standalone.lua # 4.x
python -I tools/luacheck_syntax.py "$LUPA" src
python -I tools/build.py                       # dist/LibriMela-v<ver>.zip
```

Emulatore (WSL `Ubuntu-24.04`): `tools/emulatore.sh`, comandi nell'intestazione dello script.
L'ambiente (`$KODEV`, predefinito `~/koreader-dev`) è dell'utente: per le prove usare
un'istanza propria (`SEP=1` con `INST`, `OUT` e `DISP` propri) e non toccare cartelle e schermi
di altre sessioni. `stop` manda TERM solo a KOReader, aspetta che salvi, poi chiude Xvfb, e dice
le righe delle statistiche prima e dopo e se l'uscita è stata pulita. Copiando un profilo di prova, controllare `home_dir` in
`settings.reader.lua`: deve puntare ai libri di quel profilo.
