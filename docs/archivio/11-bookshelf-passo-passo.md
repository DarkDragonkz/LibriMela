# 11 · Home e libreria con Bookshelf, passo passo

Risultato: all'avvio di KOReader compare una Home come quella di Apple Books, con le copertine del libro in corso ("Letti di recente"), l'**obiettivo giornaliero**, la **serie di lettura** e gli scaffali (serie, autori, raccolte), nei colori del tema "Apple Books".

Nomi dei menu: quelli della traduzione italiana di Bookshelf (`locale/it.po`, versione 6.6.1). Se una voce non corrisponde, è cambiata in una versione successiva.

## Prima di iniziare
- KOReader **v2025.08 o successivo** (meglio v2026.03 o successivo).
- **Cover Browser** (plugin di sistema) deve essere **attivo**: Strumenti > Gestione plugin.
- **ProjectTitle NON deve essere installato** (incompatibile: vedi `08-matrice-compatibilita.md`).
- Wi-Fi non necessario.

## 1. Scaricare Bookshelf (sul PC)
1. Apri https://github.com/AndyHazz/bookshelf.koplugin/releases/latest
2. In *Assets* scarica **`bookshelf.koplugin.zip`** (non "Source code").
3. Tasto destro > *Estrai tutto*: ottieni la cartella `bookshelf.koplugin`.

## 2. Copiare sul Kindle
1. Collega il Kindle al PC.
2. Copia `bookshelf.koplugin` in `koreader/plugins/`.
3. Dal pacchetto Apple Books copia la cartella `opzionali/bookshelf-theme/Apple Books` in
   `koreader/settings/bookshelf/ornaments/` (crea `bookshelf` e `ornaments` se mancano).
   Controllo: deve esistere `koreader/settings/bookshelf/ornaments/Apple Books/theme/theme.json`.
4. Espelli il Kindle e avvia KOReader.

## 3. Aprire KOReader sulla Home
1. Nel file browser: menu in alto > prima scheda (icona cartella) > **Avvia con** > **bookshelf**.
2. Riavvia KOReader: si apre la Home di Bookshelf.

## 4. Tema "Apple Books"
1. In Bookshelf apri il menu di Bookshelf (icona menu in alto) > **Tema**.
2. Scegli **Apple Books** (tra i theme pack, accanto a "Semplice").
   Effetto: pagina bianca, testo grafite #1C1C1E, avanzamento e segnalibri arancio #FF9500, schede grigio chiaro, in modalità notte nero con testo chiaro.

## 5. Moduli come Apple Books
Nella Home: menu di Bookshelf > **Moduli** > **Aggiungi modulo…**, poi aggiungi nell'ordine:
1. **Letti di recente**: le copertine dei libri in corso ("Continua a leggere").
2. **Obiettivi di lettura**: imposta l'**obiettivo giornaliero** (Apple propone 5 minuti al giorno; tu scegli) e, se vuoi, l'obiettivo annuale di libri.
3. **Serie di lettura**: i giorni consecutivi di lettura.
4. **Statistiche di lettura** (facoltativo).
I dati vengono dal plugin Statistiche di KOReader: nessun secondo archivio.

## 6. Scaffali (Libreria, Raccolte, Da leggere, Letti)
- Le **Raccolte** di KOReader (tieni premuta una copertina > Aggiungi a raccolta) diventano scaffali: crea "Da leggere" e "Letti" per avere le stesse raccolte di Apple Books.
- Lo **stato del libro** (in lettura / completato / sospeso) è quello nativo di KOReader: la scheda di fine libro attivata da Apple Books > Accortezze lo imposta a "Letto".
- Gli scaffali per serie, autore e genere sono automatici dai metadati dei libri.

## 7. Se qualcosa non va
| Problema | Soluzione |
|---|---|
| Bookshelf non compare | Cover Browser disattivato, oppure KOReader troppo vecchio |
| Il tema "Apple Books" non è elencato | Percorso sbagliato: serve `.../ornaments/Apple Books/theme/theme.json` |
| Copertine mancanti | Bookshelf le estrae al primo passaggio: attendi o apri la cartella dei libri |
| Vuoi tornare al file browser | Prima scheda > Avvia con > file browser; per rimuovere Bookshelf cancella `koreader/plugins/bookshelf.koplugin` |
