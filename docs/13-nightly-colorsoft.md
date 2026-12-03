# 13 · Passare a KOReader nightly (Colorsoft e temi colorati)

> **Stato (v2.2.0).** I test H e I sono conclusi: anche su nightly una pagina colorata lampeggia a ogni cambio pagina, quindi dalla v2.0 le pagine dei libri sono solo bianche o grigie e l'opzione «Pagine colorate senza lampo» non esiste più. La nightly resta consigliata: dà i waveform a colori Kaleido, usati dalla v2.2 per i **fumetti con «Colori pieni»** (Apple Books > Fumetti e manga), e i colori delle evidenziazioni nativi. Per controllare: Apple Books > Avanzate > **Diagnostica schermo e colori**. Le istruzioni per passare al canale nightly qui sotto restano valide; i test H/I sono storici.

## Perché
Con KOReader **v2026.07.1** (stabile) il Kindle Colorsoft non ha ancora le modalità di aggiornamento a colori del pannello Kaleido (`hasKaleidoWfm` assente in `device.lua`; in koreader-base `6e4bc81` il cambio pagina usa sempre GLR16, in grigio). Con una pagina colorata (Seppia, Carta, Calmo…) ogni cambio pagina lampeggia; con la pagina bianca no (test C/D).
Le versioni di sviluppo ("nightly", verificate sul codice del 26-11-2026) aggiungono quelle modalità (GLRC16/GCC16). Con l'opzione del plugin **«Pagine colorate senza lampo»** le pagine colorate chiedono la modalità a colori. **Non è garantito** che elimini il lampo: va provato (test H/I).

## Prima: backup (2 minuti)
1. Collega il Kindle al PC e copia la cartella **`koreader`** sul Desktop (contiene impostazioni, statistiche, plugin; i libri e le note stanno nei `.sdr` accanto ai libri e non vengono toccati dall'aggiornamento).

## Passare al canale nightly (dal Kindle, serve il Wi-Fi)
Nomi del menu da `otamanager.lua` (in italiano potrebbero differire leggermente):
1. Attiva il Wi-Fi.
2. In KOReader apri il menu in alto, **ultima scheda (☰)** > **Aggiornamento** (*Update*) > **Impostazioni** (*Settings*) > **Canale di aggiornamento** (*Update channel*) > **Sviluppo** (*Development*).
3. Torna indietro: **Aggiornamento** > **Controlla aggiornamenti** (*Check for updates*) > conferma il download e l'installazione.
4. KOReader si riavvia da solo (o chiede di farlo).

Plugin, font, stili e impostazioni restano: l'aggiornamento cancella solo i file del pacchetto KOReader precedente.

## Test H — con la correzione
1. Installa **`AppleBooks-KOReader-v1.7.3-minimal.zip`** (copia la cartella `koreader`, sostituisci i file).
2. Apri un libro > Apple Books > **Diagnostica colori**: deve dire *KOReader: v2026.xx…* (non più v2026.07.1), **Waveform a colori Kaleido: sì**, **Pagine colorate senza lampo: attivo**.
3. Tema **Seppia E-Ink** (livello 1 o 3) > sfoglia 10 pagine. Annota: lampo a ogni pagina / ogni ~6 / leggero tremolio.

## Test I — senza la correzione (confronto)
Apple Books > Funzioni attive > togli **«Pagine colorate senza lampo»** > chiudi e riapri il libro > stesse 10 pagine.

## Tornare alla stabile
Menu ☰ > Aggiornamento > Impostazioni > Canale > **Stabile**. Se l'aggiornamento non propone di tornare indietro: scarica dalla pagina *Releases* ufficiale lo stesso tipo di pacchetto che avevi installato (per il Colorsoft di norma `koreader-kindlehf-v2026.07.1.zip`; esistono anche `kindle`, `kindlepw2`, `kindle-legacy` per altri firmware) (github.com/koreader/koreader/releases) ed estrai la sua cartella `koreader` sopra quella del Kindle, oppure ricopia il backup del Desktop.
