# Installazione (LibriMela 4)

Tempo: 10 minuti. Non serve toccare KUAL, il jailbreak o il firmware: LibriMela è un plugin di
KOReader.

## Requisiti

- KOReader **v2026.03 o successivo** (le versioni stabili degli ultimi 12 mesi). Verifica: menu in alto › ☰ › *Aiuto* › *Versione*.
- I plugin di KOReader *Statistiche* e *Cover Browser* attivi (lo sono di serie): le statistiche
  servono alla schermata Lettura, Cover Browser alle copertine.
- Per i colori: *Impostazioni (ingranaggio) › Schermo › Rendering a colori* attivo.
- Facoltativo: Tascabile E-Ink (serie e capitoli nella Libreria). SimpleUI non serve: dalla 4.10.26
  LibriMela non lo considera, e se è acceso la Home di LibriMela parte lo stesso (due Home
  insieme non sono provate).

## 1. Copia di sicurezza (consigliata)

1. Collega il Kindle al PC con il cavo USB (in KOReader, se compare, attiva la memoria USB).
2. Copia la cartella **`koreader`** del Kindle sul PC. Contiene impostazioni, statistiche, note,
   segnalibri e plugin; i libri restano dove sono.

LibriMela fa comunque una sua copia delle impostazioni di KOReader che cambia, al primo avvio, in
`koreader/settings/librimela_backup/`.

## 2. Controllo del pacchetto (facoltativo)

Accanto a ogni ZIP della release c'è il file `.sha256`. In PowerShell:

```powershell
Get-FileHash LibriMela-vX.Y.Z.zip -Algorithm SHA256
```

Il valore deve coincidere con quello del file `LibriMela-vX.Y.Z.zip.sha256`.

## 3. Copia dei file

1. Estrai lo ZIP (tasto destro › *Estrai tutto*).
2. Trascina la cartella **`koreader`** dello ZIP nella radice del Kindle e rispondi **Sì** a
   «Unisci cartelle».

Vengono aggiunti solo:

```
koreader/plugins/librimela.koplugin/
koreader/styletweaks/AppleBooks/
koreader/fonts/applebooks/
```

3. Espelli il Kindle e scollegalo.

**Chi aveva «Apple Books Experience» (fino alla 2.2):** cancella
`koreader/plugins/applebooks-experience.koplugin`. Dalla 4.10.24 LibriMela non riprende più le sue
impostazioni: si parte dai valori predefiniti, e il file `applebooks_experience.lua` resta com'è.

## 4. Primo avvio

1. Avvia KOReader: compare un messaggio di benvenuto.
2. Scegli l'aspetto in *menu in alto › Impostazioni (ingranaggio) › LibriMela › Home e
   interfaccia*. Finché non scegli resta l'interfaccia nativa di KOReader.
   - **Home LibriMela (autonoma)**: Home, Libreria, Cerca e Altro con la barra in basso. Sotto,
     «Avvia KOReader nella Home» la apre a ogni avvio.
   - **Interfaccia nativa di KOReader**: nessuna Home; restano le funzioni di lettura.
3. Per tema, barra di stato e gesti in un colpo: apri un libro, *menu in alto › Tipografia ›
   LibriMela › Configurazione consigliata…*.

## 5. Parti facoltative (cartella `opzionali` dello ZIP)

| File | Dove va | A cosa serve |
|---|---|---|
| `Calibrazione Apple Books.epub` | cartella dei libri | prova di temi, colori delle evidenziazioni e sillabazione sul pannello |

Fino alla 4.10.26 c'erano anche la patch delle copertine arrotondate per Cover Browser e il tema
per Bookshelf: dalla 4.10.27 non ci sono più (D89). Se li avevi copiati, puoi cancellarli (i
percorsi sono in [07-disinstallazione-e-ripristino.md](07-disinstallazione-e-ripristino.md)).

## Risoluzione dei problemi

| Sintomo | Cosa fare |
|---|---|
| Nelle impostazioni non c'è «LibriMela» | La cartella deve essere `koreader/plugins/librimela.koplugin/main.lua`. Controlla anche *Strumenti › Gestione plugin*. |
| La Home non si apre o si blocca | Riavvia KOReader: se l'avvio nella Home non riesce due volte di fila, KOReader riparte nella libreria nativa. Poi *LibriMela › Home e interfaccia › Interfaccia nativa*. In *LibriMela › Avanzate › Informazioni* c'è l'esito dell'ultimo avvio. |
| Sfondo grigio invece che colorato | *Rendering a colori* spento. |
| «Font non installato» | Manca `koreader/fonts/applebooks/`: copiala e riavvia. |
| L'aggiornamento non parte | Serve il Wi-Fi acceso. Il messaggio dice il motivo (rete, certificato, file troppo grande, SHA-256 diverso); la versione installata resta quella di prima. |
| Altro | Manda `koreader/crash.log` con la segnalazione (vedi [CONTRIBUTING.md](../CONTRIBUTING.md)). |
