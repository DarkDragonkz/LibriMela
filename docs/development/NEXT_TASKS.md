# Prossimi task (in ordine)

1. **Prova sul Kindle** dello ZIP alpha.1 (utente): criteri 1–10, con `crash.log` se
   qualcosa non va.
2. ~~B1 — Libreria LibriMela~~ fatto (alpha.2).
3. **B2 — Filtri per stato e vista elenco**: In lettura / Terminati / Da leggere
   (`BookList.getBookStatus`); ordine per autore; vista elenco (riga con copertina piccola).
   Poi ricerca locale per titolo/autore (InputDialog → filtro su `Data.bookInfo`).
4. **B3 — Home**: sezioni «Da leggere» (status new/abandoned? da definire) e «Aggiunti
   di recente» (mtime), solo se c'è spazio.
5. **C1 — Content Provider API**: `librimela/content/registry.lua` (API_VERSION 1,
   campi del contratto SimpleUI `sui_external_content`: id, items, owns, open, actions,
   search_online), documento `docs/development/CONTENT_API.md`.
6. **C2 — Adattatore Tascabile** (ramo separato di Tascabile): registrazione anche presso
   LibriMela; deduplicazione dei CBZ con `owns`; «Continua» unificato.

Comandi utili: vedi `CLAUDE.md` (test, emulatore, build).
