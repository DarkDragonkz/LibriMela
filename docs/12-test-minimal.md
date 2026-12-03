# 12 · Test passo passo con la versione minimal

Scopo: capire **cosa** causa il lampo (azzurro/rosa o nero) al cambio pagina. Si parte da KOReader pulito e si aggiunge una cosa alla volta. Usa sempre **lo stesso libro e le stesse pagine** (es. Dune, le pagine con le illustrazioni) e sfoglia 10 pagine avanti a ogni passo.

## Passo 0 — KOReader com'era prima (con la versione già installata)
1. Apri un libro > Apple Books > Avanzate > **Backup e ripristino** > **Ripristina tutto e disattiva il plugin…** > Ripristina > **Riavvia**.
   Rimette le impostazioni originali di KOReader: refresh, barra di stato, fine libro, salvaschermo, font dei menu, colori delle evidenziazioni.
2. Controlla: Impostazioni (ingranaggio) > Schermo > refresh completo: lascia il valore che avevi in origine (KOReader di serie: ogni 6 pagine).
3. **Test A**: sfoglia 10 pagine con immagini.
   - Il lampo c'è anche così → è il comportamento di KOReader/Colorsoft, non del plugin. Dimmelo e lavoriamo su quello.
   - Il lampo non c'è → prosegui.

## Passo 1 — Installa la minimal
1. Collega il Kindle. **Cancella** `koreader/settings/applebooks_experience.lua` (le impostazioni del plugin: così riparte da zero).
2. Copia la cartella `koreader` di `AppleBooks-KOReader-v1.7.0-minimal.zip` nel Kindle, sostituendo i file.
3. Riavvia KOReader. Attivi: **solo temi di lettura e pannello «Aa»**.
4. **Test B**: stesso libro, stesse 10 pagine, con il tema che usi di solito.
5. **Test C**: stessa cosa col tema **Originale** (pagina bianca). Se il lampo c'è con Seppia ma non con Originale, il colore della pagina è parte del problema.

## Passo 2 — Una funzione alla volta
Apple Books > Avanzate > **Funzioni attive**. Attivane **una**, **chiudi e riapri il libro**, fai il test, annota il risultato. Ordine consigliato:
1. Barra di stato Apple Books (poi Apple Books > Barra di stato e intestazione > Attiva barra «Apple Books»)
2. Intestazione in alto
3. Segnalibro a nastro
4. CSS editoriale
5. Menu di selezione Apple Books
6. Proteggi fumetti e immagini
7. Niente lampo a colori sulle immagini (libri)

Infine, solo se vuoi: Apple Books > Schermo e refresh (prova Bilanciato).

## Cosa mandarmi
Per ogni passo: **lampo sì/no** e, se sì, di che colore (nero, azzurro/rosa) e se capita **su ogni pagina** o **solo su quelle con immagini**. Anche solo una riga per passo basta; un video breve aiuta per il passo in cui compare.
