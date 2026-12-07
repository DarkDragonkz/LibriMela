# Prossimi task

Aggiornato all'08/12/2026, dopo la riconciliazione finale con Tascabile E-Ink 0.28.0 (4.10.10, `FINAL_AUDIT.md`). Stato di ogni requisito in
[`REQUIREMENTS_MATRIX.md`](REQUIREMENTS_MATRIX.md); versioni pubblicate in
[`RELEASE_STATUS.md`](RELEASE_STATUS.md). Si lavora solo su `main` (vedi `CLAUDE.md`).

## Aperti, in ordine

1. **Prova sul Kindle Colorsoft** dall'updater integrato (utente). Nessuna voce è verificata sul
   dispositivo. Da guardare per prime:
   - tendina dall'alto su Tascabile;
   - Altro › Aggiornamenti, compresa la riga KOReader (nell'emulatore non c'è OTA);
   - ritorno a LibriMela dopo un libro aperto dal file manager;
   - Terminati dopo una rinomina (4.10.4);
   - «Stato di lettura del libro» a fine libro (4.10.5);
   - tempi della Libreria con la libreria reale (E-1, E-2);
   - anello dell'obiettivo (LM-113);
   - «Ripristina la Home di prima» con SimpleUI vero (orologio, data e batteria tornano, 4.10.9).
2. **Correzioni da quanto emerge sul Kindle**, con release intermedie come finora.
3. **Lato Tascabile:** nessuna voce aperta. T-01…T-07 e LM-020 sono chiuse con Tascabile 0.28.0
   (`KNOWN_LIMITATIONS.md` §5); T-03 ha un caso limite chiuso per scelta di Tascabile. I contratti
   sono in `TASCABILE_INTEGRATION_HANDOFF.md`, «Riconciliazione finale».
4. **E-1, indice persistente su disco**: non introdotto (decisione motivata in
   `PERFORMANCE_REPORT.md`); si riapre se i tempi del Kindle, letti dal log, superano circa 1 s.

## Eccezioni accettate e limiti noti

Lista unica in [`KNOWN_LIMITATIONS.md`](KNOWN_LIMITATIONS.md).

## Chiusi di recente

| Richiesta | Versione |
|---|---|
| Altro: l'ultima scheda non va più sotto la barra (con scorrimento di riserva) | 4.10.2 |
| Capitoli di Tascabile con il nome della serie nella Cronologia (alias persistenti) | 4.10.2 |
| Titoli e autori nella Home accorciati a parola intera | 4.10.2 |
| Ricerca in Indice e annotazioni | 4.10.3 |
| Parità funzionale della Libreria (`LIBRARY_PARITY.md`) e «Stato…» | 4.10.3 |
| Terminati riconosciuti dopo rinomina o spostamento | 4.10.4 |
| Revisione delle finestre native residue e 77 stringhe tradotte | 4.10.5 |
| Interfaccia nativa senza hook, impostazioni protette, limiti dell'updater | 4.10.7 |
| Limiti della Libreria dichiarati, documentazione della 4.x | 4.10.8 |
| Correzioni della revisione indipendente (sicurezza e correttezza) | 4.10.9 |
| Segnalazione 14: Libreria in orizzontale senza titoli sotto la paginazione | 4.10.10 |
| «Ordina e filtra» scorrevole quando non entra nello schermo | 4.10.10 |
| Ordine «Aggiornati» (`updated_time`, Content API MINOR 2) | 4.10.10 |
| Riconciliazione con Tascabile 0.28.0 (T-01…T-07, aggiornamenti nei due ordini) | 4.10.10 |

Le fasi precedenti sono tutte chiuse:
- D1–D4.11 (alpha.7–alpha.12);
- D5, audit UI/UX (alpha.13);
- D6.1, D6.2, D7 ed E (4.2.0–4.9.2);
- richieste 7–12 di Tascabile (4.10.0).

Il dettaglio è in `CHANGELOG.md`, `REQUIREMENTS_MATRIX.md` e `ROADMAP_4.0.md`.

Comandi utili: vedi `CLAUDE.md` (test, emulatore, build).
