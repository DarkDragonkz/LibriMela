# Prossimi task (in ordine)

1. **Prova sul Kindle** dello ZIP alpha.1 (utente): criteri 1–10, con `crash.log` se
   qualcosa non va.
2. **B1 — Libreria LibriMela**: `librimela/standalone/library.lua`, finestra come la Home
   (stessa barra, scheda Libreria attiva): griglia 4×3 di copertine paginata (frecce,
   niente scorrimento), sorgente = file della cartella home ricorsiva via
   `FileChooser`/`lfs` + `Data.bookInfo`; tocco = apri, pressione = mostra nella cartella.
   Router: `tab = "library"`, pagina salvata in `Router.state`.
3. **B2 — Filtri e ordinamento**: Tutti / Libri / Fumetti / PDF; In lettura / Terminati /
   Da leggere (status BookList); ordine: recenti, titolo, autore, aggiunti (mtime).
4. **B3 — Home**: sezioni «Da leggere» (status new/abandoned? da definire) e «Aggiunti
   di recente» (mtime), solo se c'è spazio.
5. **C1 — Content Provider API**: `librimela/content/registry.lua` (API_VERSION 1,
   campi del contratto SimpleUI `sui_external_content`: id, items, owns, open, actions,
   search_online), documento `docs/development/CONTENT_API.md`.
6. **C2 — Adattatore Tascabile** (ramo separato di Tascabile): registrazione anche presso
   LibriMela; deduplicazione dei CBZ con `owns`; «Continua» unificato.

Comandi utili: vedi `CLAUDE.md` (test, emulatore, build).
