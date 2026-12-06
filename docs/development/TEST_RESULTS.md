# Risultati dei test — LibriMela 4.0

## Baseline (main @ ed94d5c, 3.4.2, prima delle modifiche)

- `tools/test_librimela.lua` (LuaJIT 2.1 via lupa): **279 passati, 0 falliti**.

## Milestone A (4.0.0-alpha.1)

### Automatici (Windows, lupa/LuaJIT 2.1)

| Suite | Risultato |
|---|---|
| `python -I tools/run_tests.py <lupa> src/koreader/plugins/librimela.koplugin` | 279/279 |
| `… test_standalone.lua` (router, guardia, streak, hook icona casa, updater semver) | 51/51 |
| `python -I tools/luacheck_syntax.py <lupa> src/koreader/plugins/librimela.koplugin` | 25 file, 0 errori |

### Emulatore KOReader (WSL, commit b32d91a = stesso del Kindle; 1272×1696, 300 dpi, colori)

Profilo: copia della copia del Kindle (`~/koreader-dev/kindle_us_lm4a`, SimpleUI
disattivato, Tascabile attivo). Screenshot reali in `screenshots/` (ridotti al 50%).

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| 1 | Avvio in modalità standalone → Home con dati reali (Dune 25%, 2 giorni di fila) | OK | 01 |
| 2 | Tocco su Dune → lettore alla posizione salvata | OK | 02 |
| 3 | Due pagine avanti, controlli al centro | OK | 03 |
| 4 | ✕ → ritorno alla Home; sidecar `percent_finished` = 0.24637 (1764/7160) | OK | 04 |
| 5 | Libreria → FileManager nativo (Cover Browser) | OK | 05 |
| 6 | Icona casa del FileManager → Home | OK | — |
| 7 | Altro → finestra azioni; Impostazioni di KOReader sopra la Home | OK | 07, 08 |
| 8 | Esplora → Tascabile sopra la Home | OK | 09 |
| 9 | Capitolo di Tascabile (rete) → lettore → ✕ → Home | OK (torna alla Home, non a Tascabile) | 12 |
| 10 | Copertine mancanti indicizzate in background, Home ridisegnata | OK | 14 |
| 11 | Guardia d'avvio (`home_boot_pending`) → libreria nativa, flag cancellato | OK | 13 |
| 12 | Altro → Torna all'interfaccia nativa → icona casa di nuovo nativa, `ui_mode = "native"` | OK | 15 |
| 13 | Avvio diretto nella Home in modalità notte | OK | 16 |
| — | Errori Lua nel registro durante tutte le prove | nessuno | — |

## B1 — Libreria (4.0.0-alpha.2)

Automatici: 279/279 · `test_standalone.lua` 66/66 (scansione con .sdr/nascosti/limite,
filtri, ordini, ritorno alla Libreria, una schermata alla volta) · sintassi 27 file.

Emulatore (stesso profilo, 15 libri: Dune + 4 di prova + 10 copie in `Books/Prova`):

| # | Prova | Esito | Screenshot |
|---|---|---|---|
| B1 | Home → Libreria: 15 titoli, griglia 4×2, «Pagina 1 di 2» | OK | 20 |
| B2 | Freccia › → pagina 2 | OK | 21 |
| B3 | Filtro Fumetti → 1 titolo; copertina indicizzata in background | OK | 22 |
| B4 | Ordina: Recenti → Titolo | OK | — |
| B5 | Fumetto aperto dalla Libreria → ✕ → Libreria con filtro e ordine, 17% | OK | 25 |
| B6 | Libreria → Home: il fumetto è primo in «Continua a leggere» | OK | 26 |
| — | Errori Lua nel registro | nessuno | — |

### Non ancora provato

- Kindle Colorsoft reale (da fare: installazione dello ZIP, punti 1–10 dei criteri).
- Risoluzione Paperwhite, Cerca (FileSearcher), Cronologia/Raccolte dalla Home,
  libreria vuota (nessuna cronologia), assenza di Tascabile (barra a 4 schede: coperta
  solo dal codice e dal test di `Home.tabs`).
