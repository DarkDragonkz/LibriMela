# 06 · Installazione (Windows 11 → Kindle Colorsoft)

Tempo: 10 minuti. Non serve toccare KUAL, il jailbreak o il firmware.

## Requisiti
- KOReader **v2025.08 o successivo** (consigliato v2026.07.1). Verifica: KOReader > Menu (icona ☰) > *Aiuto* > *Versione*.
- Il plugin di sistema **Cover Browser** e **Statistiche** attivi (lo sono di default).
- *Impostazioni (ingranaggio) > Schermo > Rendering a colori*: **attivo** (altrimenti i temi diventano grigi).

## 1. Backup preliminare (consigliato, 1 minuto)
1. Collega il Kindle al PC con il cavo USB. In KOReader, se compare la richiesta, scegli di attivare la memoria USB. (In alternativa esci da KOReader e collega il Kindle.)
2. In Esplora file apri l'unità **Kindle** e copia la cartella **`koreader`** sul Desktop (contiene impostazioni, statistiche e plugin; i libri restano dove sono).

Il plugin fa comunque una propria copia al primo avvio in `koreader/settings/applebooks_backup/`.

## 2. Copia dei file
1. Estrai `AppleBooks-KOReader-v2.2.0.zip` (tasto destro > *Estrai tutto*).
2. Apri la cartella estratta: contiene `koreader`, `opzionali`, `docs`.
3. Trascina la cartella **`koreader`** dello ZIP sull'unità **Kindle**, nella radice (dove c'è già `koreader`).
4. Windows chiede di **unire le cartelle**: rispondi **Sì**. Se chiede di sostituire file: non dovrebbe succedere (sono tutti nuovi); in caso, scegli *Ignora*.

Vengono aggiunti solo:
```
koreader/plugins/applebooks-experience.koplugin/
koreader/styletweaks/AppleBooks/
koreader/fonts/applebooks/
```
5. Espelli il Kindle in sicurezza (icona USB > *Espelli Kindle*) e scollegalo.

## 3. Primo avvio
1. Avvia KOReader (da KUAL come di consueto). Compare un messaggio di benvenuto.
2. Apri un EPUB.
3. Tocca la parte alta della pagina > scheda **Tipografia** (seconda icona) > **Apple Books** > **Configurazione consigliata…** > *Applica*.
   Attiva: tema Seppia E-Ink, barra di stato "Apple Books", colori evidenziazioni E-Ink, profilo Classico per il libro e gesto "Aa".
4. Accetta il riavvio quando richiesto (serve per il gesto).
5. Da ora: **tocca l'angolo in basso a destra** della pagina per il pannello **Temi e impostazioni**.

Per rendere il profilo predefinito per tutti i libri: Apple Books > Tipografia > Profili tipografici > **tieni premuto** "Classico".

## 4. Libreria stile Apple Books (scegli UNA strada)

### A. Bookshelf (consigliata: Home, Continua a leggere, obiettivi)
Guida completa con i nomi dei menu: `11-bookshelf-passo-passo.md`.
1. Scarica `bookshelf.koplugin.zip` dalla pagina *Releases* ufficiale: https://github.com/AndyHazz/bookshelf.koplugin/releases/latest (versione verificata in questo progetto: 6.6.1).
2. Estrai e copia `bookshelf.koplugin` in `koreader/plugins/`.
3. Copia la cartella dello ZIP `opzionali/bookshelf-theme/Apple Books` in `koreader/settings/bookshelf/ornaments/` (crea le cartelle se mancano). Risultato: `koreader/settings/bookshelf/ornaments/Apple Books/theme/theme.json`.
4. Riavvia. Nel file browser: Menu > prima scheda > *Avvia con* > **bookshelf**.
5. In Bookshelf: *Tema* > **Apple Books**. Aggiungi i micro-moduli *Obiettivo di lettura*, *Serie di lettura*, *Ultimi libri*.
6. **Non** installare ProjectTitle insieme a Bookshelf.

### B. Cover Browser nativo (leggera)
1. Nel file browser: Menu > ingranaggio > **Apple Books** > Libreria > **Griglia «Apple Books» (Cover Browser)** > Riavvia.
2. Per gli angoli arrotondati copia `opzionali/patches/2-applebooks-covers.lua` in `koreader/patches/` (crea la cartella) e riavvia.

### C. ProjectTitle (alternativa)
Richiede Cover Browser **disattivato** (Strumenti > Gestione plugin). Incompatibile con Bookshelf e con la patch copertine.

## 5. Calibrazione (Fase 8)
Copia `opzionali/Calibrazione Apple Books.epub` nella cartella dei libri e segui `09-checklist-test.md`, sezione D.

## 6. Impostazioni consigliate di KOReader (manuali, facoltative)
- *Impostazioni > Schermo > Refresh completo*: ogni 6-8 pagine (riduce il ghosting dei temi colorati).
- *Impostazioni > Schermo > Lampeggia ai confini dei capitoli*: attivo.
- *Tipografia > animazione del cambio pagina*: disattivata.
- Plugin *Appearance* (solo se vuoi colori/angoli anche nei menu): in *Appearance > Book > Background color* spegni **Apply to reader pages**.

## Risoluzione problemi
| Sintomo | Causa / soluzione |
|---|---|
| Il menu "Apple Books" non c'è | Cartella copiata male: deve essere `koreader/plugins/applebooks-experience.koplugin/main.lua`. Controlla anche Strumenti > Gestione plugin. |
| Sfondo grigio invece di seppia | *Rendering a colori* spento. |
| Font "non installato" | Manca `koreader/fonts/applebooks/`; dopo averla copiata riavvia KOReader. |
| Il gesto non apre il pannello | Riavvia; verifica *Impostazioni > Tocchi e gesti > Tocco negli angoli > In basso a destra*. |
| Fumetto scuro o invertito di notte | Apple Books > Fumetti e manga > «Colori reali in modalità notte» spento, oppure per quel fumetto «Notte: invertito» nel pannello «Aa» (opzione nativa «Inverti documento»). |
