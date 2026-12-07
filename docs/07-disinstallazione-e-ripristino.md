# 07 · Disinstallazione e ripristino

Libri, avanzamento, evidenziazioni, note, segnalibri (cartelle `.sdr`) e statistiche (`statistics.sqlite3`) **non vengono mai modificati** dal plugin: restano intatti in ogni scenario qui sotto.

## Livello 1 — Spegnere una sola funzione
Apple Books > Avanzate > **Funzioni attive**: temi, CSS editoriale, barra di stato, intestazione, menu di selezione, nastro, colori reali dei fumetti si spengono singolarmente.

## Livello 2 — Disattivare il plugin (reversibile)
KOReader > Strumenti > **Gestione plugin** > togli la spunta a *Apple Books Experience* > riavvia.
KOReader torna al comportamento standard. Restano attive solo le impostazioni che avevi scelto di salvare come predefinite (profilo, palette, preset barra): per toglierle usa il livello 3 *prima* di disattivare.

## Livello 3 — Ripristino completo dal menu (consigliato prima di disinstallare)
Apple Books > Avanzate > **Backup e ripristino** > **Ripristina tutto e disattiva il plugin…** > *Ripristina* > *Riavvia*.
Rimette i valori originali di: font dei menu, profilo schermo E-Ink, azione di fine libro, salvaschermo, esportazione, lingue Wikipedia, font/dimensione/interlinea/margini predefiniti, lingua di sillabazione di riserva, colori delle evidenziazioni, barra di stato (ricarica il preset "Prima di Apple Books"), griglia di Cover Browser. Rimuove il preset "Apple Books". Il gesto dell'angolo in basso a destra resta: toglilo da *Impostazioni > Tocchi e gesti* oppure col livello 5.

## Livello 4 — Disinstallazione completa (con il Kindle collegato al PC)
> **Attenzione** — se hai attivato *Accortezze > Menu in font Inter*, i menu di KOReader usano i file in `koreader/fonts/applebooks/inter/`. Esegui **prima** il livello 3 (oppure *Accortezze > Ripristina le accortezze*) e riavvia: solo dopo cancella la cartella dei font. Se l'hai già cancellata e KOReader non si avvia, ricopia `koreader/fonts/applebooks/` dallo ZIP, avvia, ripristina, poi cancella.

Elimina:
```
koreader/plugins/applebooks-experience.koplugin/
koreader/styletweaks/AppleBooks/
koreader/fonts/applebooks/
koreader/settings/applebooks_experience.lua
koreader/patches/2-applebooks-covers.lua                 (se l'avevi copiata)
koreader/settings/bookshelf/ornaments/Apple Books/       (se usavi Bookshelf)
```
Conserva `koreader/settings/librimela_backup/` finché non sei sicuro, poi eliminala. Chi ha usato una versione precedente alla 3.0 (quando il plugin si chiamava diversamente) può trovare le copie più vecchie in `koreader/settings/applebooks_backup/`.
Nota: se avevi attivato a mano qualche file di `styletweaks/AppleBooks` dal menu nativo, KOReader dimentica semplicemente le voci mancanti.

## Livello 5 — Ripristino dei file originali (emergenza)
Se qualcosa non va dopo un aggiornamento o un errore:
1. Esci da KOReader e collega il Kindle al PC.
2. Apri `koreader/settings/librimela_backup/` e scegli la cartella con la data **più vecchia** (copia del primo avvio).
3. Copia `settings.reader.lua` in `koreader/` e `gestures.lua` / `profiles.lua` in `koreader/settings/`, sostituendo.
4. In alternativa usa la copia della cartella `koreader` fatta sul Desktop al passo 1 dell'installazione.

## Dopo un aggiornamento di KOReader
Gli aggiornamenti OTA cancellano solo file che facevano parte del pacchetto precedente: plugin, font e stili aggiunti restano. Se un aggiornamento futuro cambiasse un'API usata, alcune funzioni sono protette (la patch copertine si disattiva da sola, il CSS è calcolato in modo protetto), ma altre potrebbero dare errori: in quel caso disattiva il plugin dal livello 2 (o elimina la sua cartella) e controlla `koreader/crash.log`. KOReader torna subito al comportamento standard.
