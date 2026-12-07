# Prossimi task

Aggiornato al 07/12/2026, dopo la 4.10.5. Stato di ogni requisito in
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
   - anello dell'obiettivo (LM-113).
2. **Correzioni da quanto emerge sul Kindle**, con release intermedie come finora.
3. **Lato Tascabile** (repository separato, non si modifica da qui):
   - LM-055 / LM-014: serie scaricate fuori dalla libreria con `storage = "downloaded"`;
   - LM-020: titoli troncati nel menu copertine;
   - LM-032 e LM-038b: contratti pronti in LibriMela.

   Le proposte sono in `TASCABILE_INTEGRATION_HANDOFF.md`.
4. **E-1, indice persistente su disco**: rinviato finché i tempi misurati sul Kindle non lo
   chiedono (le misure su PC ed emulatore sono in `TEST_RESULTS.md` «4.9.0»).
5. **C3, ritorno dai capitoli**: un capitolo letto da «Riprendi» (Home o Libreria) deve tornare,
   alla chiusura, alla scheda della serie sopra la stessa schermata. Serve la rete vera: nell'emulatore
   non è stato riprovato dalla 4.x.

## Eccezioni accettate (si rivalutano solo se l'utente lo chiede)

- La tastiera virtuale resta di KOReader (solo la cornice è grigia).
- Il contenuto grafico di «Mappa del libro» e «Navigatore di pagina», il testo del dizionario e la
  vista a copertine delle raccolte restano di KOReader (titoli e cornici sono di LibriMela).
- Le caselle di spunta di «Cerca nel libro» e le icone di zoom dei PDF restano di KOReader.
- Le note a piè di pagina (`FootnoteWidget`) e l'ordinamento (`SortWidget`) non hanno una
  cornice da ridisegnare.
- Limiti dell'emulatore: LM-128 (errori di rete), LM-101 (nessun dizionario), OTA di KOReader.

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

Le fasi precedenti sono tutte chiuse:
- D1–D4.11 (alpha.7–alpha.12);
- D5, audit UI/UX (alpha.13);
- D6.1, D6.2, D7 ed E (4.2.0–4.9.2);
- richieste 7–12 di Tascabile (4.10.0).

Il dettaglio è in `CHANGELOG.md`, `REQUIREMENTS_MATRIX.md` e `ROADMAP_4.0.md`.

Comandi utili: vedi `CLAUDE.md` (test, emulatore, build).
