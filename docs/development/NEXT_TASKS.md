# Prossimi task

Aggiornato all'08/12/2026 (4.10.10). Priorità dell'utente: stabilità sul Kindle, estetica e
rifinitura, codice più snello; niente funzioni nuove. Meno release, che accumulano correzioni
(decisioni dell'08/12/2026 in `DECISIONS.md`). Limiti accettati: `KNOWN_LIMITATIONS.md`.

## Aperti, in ordine

1. **Prove sul Kindle.** L'utente le comunica in chat; registrarle nella tabella «Prove sul Kindle»
   di `CHECKPOINT.md`. Da guardare per prime, perché nell'emulatore non si provano:
   - Altro › Aggiornamenti, compresa la riga KOReader (K-04);
   - tempi della Libreria con la libreria reale (K-07);
   - anello dell'obiettivo e minuti di oggi dopo una lettura (K-09);
   - sospensione con la Home aperta, rete assente o lenta (K-03);
   - «Ripristina la Home di prima» con SimpleUI vero (K-11).
2. **Correzioni da quanto emerge sul Kindle.**
3. **Ambiente dell'emulatore da ricreare.** `~/koreader-dev` (profili di prova, istanza `lm-inst`,
   `env.sh`, librerie finte) è stato cancellato l'08/12/2026 su richiesta dell'utente; resta
   `~/koreader` (sorgente e build dell'emulatore). `tools/emulatore.sh` legge ancora
   `~/koreader-dev/env.sh`.
4. **Matrice dei dispositivi unica**, condivisa con Tascabile: PW3 e PW4 (1072×1448), PW5
   (1236×1648), PW 2024 e Colorsoft. Incoerenza da chiudere: Colorsoft 1272×1696 in LibriMela
   (`tools/emulatore.sh`, dal `crash.log` del Kindle, e `docs/08-matrice-compatibilita.md`) contro
   1264×1680 in Tascabile (`AGENTS.md`, `emulatore.sh`).
5. **Palette unica** (token di colori, spazi e raggi in un modulo, da cui derivare `API.COLORS`):
   oggi ci sono `UI.COLOR`, `W.C`, `TMR.COLOR` e `API.COLORS`. Accento da scegliere (punto aperto in
   `docs/03-design-system.md`), solo sul Colorsoft; grigi dell'interfaccia Amazon da fissare
   nell'emulatore o con una foto del Kindle.
6. **Stile «Kindle»** in LibriMela e Tascabile, definito una volta nella UI API. Da confermare
   prima: sul Colorsoft le copertine restano a colori e solo l'interfaccia è in grigio?
7. **Versioni di KOReader supportate:** stabili degli ultimi 12 mesi, con un job di CI che controlla
   i metodi privati agganciati dagli hook; aggiornare `main.lua:4` («v2025.08 o successive»).
8. **E-1, indice persistente su disco**: non introdotto (D73, L-02); si riapre se i tempi del
   Kindle (K-07) superano circa 1 s.

Tascabile: nessuna voce aperta da questo lato (`KNOWN_LIMITATIONS.md` §5).

## Idee non prioritarie

Tiny Critter, citazioni, wallpaper, pacchetti di icone, animazioni delle copertine, editor della
Home a griglia libera, schermate multiple.
