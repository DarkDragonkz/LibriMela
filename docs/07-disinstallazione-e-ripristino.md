# Disinstallazione e ripristino (LibriMela 4)

Libri, avanzamento, evidenziazioni, note e segnalibri restano intatti in ogni caso descritto qui
sotto. Le statistiche (`statistics.sqlite3`) LibriMela le apre solo in lettura.

Evidenziazioni, note e segnalibri cambiano solo quando lo chiedi tu: il menu delle annotazioni
modifica una nota o toglie un elemento, dopo una conferma, sempre con le funzioni di KOReader.
«Elimina…» nella Libreria cancella il file del libro con il dialogo di KOReader, che chiede conferma.

Nelle cartelle `.sdr` LibriMela scrive solo queste cose:
- lo **stato del libro** (Da leggere, In lettura, In pausa, Terminato) scelto dalle azioni del libro:
  cambia solo `summary.status`, come fa il menu «Stato del libro» di KOReader; nota, voto e data
  restano. Un libro «Da leggere» torna «In lettura» quando lo apri;
- con **«Testo grassetto»** di un tema, il grassetto aggiunto: `abx_weight_added` ricorda quanto è
  stato aggiunto al peso del carattere di quel libro, e si toglie insieme al grassetto. Si scrive da
  solo quando apri un libro con un tema in grassetto;
- i **valori tipografici** che un tema manda (carattere, peso, spaziature): li salva KOReader nel
  file del libro, come quando li cambi a mano;
- con l'**impaginazione di Personalizza** (interlinea, margini, spaziatura parole, colonne), i valori
  che il libro aveva prima (`abx_layout_before`) e quelli messi da LibriMela (`abx_layout_applied`),
  dalla 4.10.15. «Ripristina tema» o Personalizza spento rimettono i valori di prima, ma solo dove
  c'è ancora il valore di LibriMela: un valore che hai cambiato a mano dopo il tema resta il tuo.
  Poi le due chiavi si cancellano; un libro aperto dopo fa lo stesso all'apertura.

## Livello 1 — Tornare all'aspetto di KOReader

*LibriMela › Home e interfaccia › Interfaccia nativa di KOReader*. Niente Home, niente menu
ridisegnati; restano temi, barra di stato e segnalibro di LibriMela. Si torna indietro dallo stesso
menu, senza riavviare.

Per spegnere una parte di LibriMela alla volta (LibriMela intero, temi, CSS, la tendina, i
menu e le finestre ridisegnati): *LibriMela › Avanzate › Se qualcosa non va*. La barra di
stato, il nastro e il tocco al centro sono in *Avanzate › Funzioni attive*.

## Livello 2 — Ripristino completo dal menu (prima di disinstallare)

1. *LibriMela › Avanzate › Backup e ripristino › Ripristina tutto e disattiva il plugin…* ›
   *Ripristina* › *Riavvia*.

Fino alla 4.10.22 c'era anche la «Home in stile Apple Books (SimpleUI)», con il suo ripristino. Dalla
4.10.23 non c'è più: se l'avevi applicata, SimpleUI tiene la sua disposizione, ma i moduli
LibriMela che la riempivano spariscono. Per tornare alla Home di prima ripristinala con la 4.10.22
prima di aggiornare, oppure ricomponila in SimpleUI.

Il ripristino rimette i valori originali delle impostazioni di KOReader che LibriMela aveva
cambiato (profilo predefinito, colori delle evidenziazioni, barra di stato, griglia di Cover
Browser, calore della luce, e dalla 4.10.15 gli angoli assegnati da «Configurazione consigliata»)
e disattiva il plugin. Gli angoli e, dalla 4.10.28, le voci della griglia di Cover Browser tornano
solo se non li hai cambiati di nuovo tu: per esempio 4 colonne scelte dopo la griglia restano 4.

### Cosa resta nei libri

Il ripristino non apre i libri, quindi nelle cartelle `.sdr` restano:
- `summary.status`: è lo stato del libro di KOReader, lo stesso del menu «Stato del libro»;
  resta e KOReader continua a usarlo;
- in un libro con il grassetto di un tema, il grassetto aggiunto e `abx_weight_added`;
- in un libro con l'impaginazione di Personalizza, interlinea, margini, spaziatura parole e colonne
  di LibriMela, con `abx_layout_before` e `abx_layout_applied`.

Lo stesso vale se spegni la funzione Temi (livello 1).

**Per riportare i libri com'erano, prima del livello 2:** scegli il tema *Originale* (se l'hai
personalizzato, prima «Ripristina tema») e apri una volta ogni libro in cui hai usato il grassetto o Personalizza. All'apertura il libro perde il
grassetto aggiunto e riprende la sua impaginazione (tranne i valori che hai cambiato a mano dopo
il tema, che restano i tuoi); le chiavi `abx_*` si cancellano.

Se hai già disinstallato: KOReader ignora le chiavi `abx_*`, che non fanno danni. Interlinea,
margini, colonne e peso del carattere si cambiano dal menu in basso di KOReader, libro per libro.

## Livello 3 — Disattivare il plugin (reversibile)

*Strumenti › Gestione plugin* › togli la spunta a *LibriMela* › riavvia. KOReader torna al suo
comportamento. Le impostazioni salvate come predefinite restano: per toglierle, livello 2 prima.

## Livello 4 — Disinstallazione completa (Kindle collegato al PC)

> **Attenzione** — se hai attivato *Accortezze › Menu in font Inter (stile iOS)*, i menu di KOReader usano i
> file di `koreader/fonts/applebooks/inter/`. Esegui **prima** il livello 2 e riavvia; solo dopo
> cancella i font. Se li hai già cancellati e KOReader non parte, ricopia
> `koreader/fonts/applebooks/` dallo ZIP, avvia, ripristina e poi cancella.

Elimina:

```
koreader/plugins/librimela.koplugin/
koreader/plugins/librimela.koplugin.old/              (copia lasciata dall'ultimo aggiornamento)
koreader/styletweaks/AppleBooks/
koreader/fonts/applebooks/
koreader/settings/librimela.lua                        (e i file librimela.lua.old / .corrupt-*)
koreader/settings/librimela_finished.lua               (libri terminati)
koreader/settings/librimela_stats_aliases.lua          (nomi dei capitoli di Tascabile)
koreader/settings/simpleui/sui_icons/applebooks.svg    (copiata fino alla 4.10.22, se usavi SimpleUI)
koreader/patches/2-applebooks-covers.lua               (fino alla 4.10.26, se l'avevi copiata)
koreader/settings/bookshelf/ornaments/Apple Books/     (fino alla 4.10.26, se usavi Bookshelf)
```

Conserva `koreader/settings/librimela_backup/` finché non sei sicuro, poi eliminala. Chi ha usato
una versione precedente alla 3.0 può trovare copie più vecchie in
`koreader/settings/applebooks_backup/` e `koreader/settings/applebooks_experience.lua`.

## Livello 5 — Ripristino dei file originali (emergenza)

1. Esci da KOReader e collega il Kindle al PC.
2. Apri `koreader/settings/librimela_backup/` e scegli la cartella con la data **più vecchia**
   (copia del primo avvio).
3. Copia `settings.reader.lua` in `koreader/` e `gestures.lua` / `profiles.lua` in
   `koreader/settings/`, sostituendo.
4. In alternativa usa la copia della cartella `koreader` fatta prima dell'installazione.

## Tornare alla versione precedente di LibriMela

Dopo un aggiornamento in-app la versione precedente resta in
`koreader/plugins/librimela.koplugin.old/`. Con KOReader chiuso: rinomina
`librimela.koplugin` (per esempio in `librimela.koplugin.nuova`), poi rinomina
`librimela.koplugin.old` in `librimela.koplugin` e riavvia. In alternativa scarica lo ZIP della
versione voluta dalle [release](https://github.com/DarkDragonkz/LibriMela/releases) e copia sopra la
cartella del plugin. Le impostazioni restano: una versione più vecchia ignora le chiavi che non
conosce.

## Dopo un aggiornamento di KOReader

Gli aggiornamenti di KOReader non cancellano plugin, font e stili aggiunti. Se una versione futura
cambiasse un'API usata da LibriMela, le parti che modificano menu e finestre si spengono da sole e
resta quella di KOReader; per il resto disattiva il plugin (livello 3) e manda
`koreader/crash.log`.
