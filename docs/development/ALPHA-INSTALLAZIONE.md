# LibriMela 4.0 alpha — installazione, prova e ritorno alla 3.4.2

Versione di prova: funzioni incomplete, mai provata su un Kindle reale.

## Prima

Collega il Kindle e copia la cartella `koreader` sul PC (backup completo: impostazioni,
statistiche, libreria di Tascabile, plugin). Annota la cartella
`koreader/plugins/simpleui.koplugin`: **non va cancellata**.

## Installazione

1. Controlla l'hash: `Get-FileHash LibriMela-v4.0.0-alpha.N.zip -Algorithm SHA256` deve
   coincidere con il valore nel file `.sha256` consegnato insieme allo ZIP.
2. Estrai lo ZIP e trascina la sua cartella `koreader` nella radice del Kindle
   («Unisci cartelle»).
3. Avvia KOReader. Disattiva SimpleUI: Strumenti > Gestione plugin > togli la spunta a
   SimpleUI, riavvia KOReader (la cartella resta, si riattiva quando vuoi).
4. Impostazioni (ingranaggio) > LibriMela > **Home e interfaccia** >
   «Home LibriMela (autonoma, alpha)».

## Da provare

Home con i libri recenti · tocco su un libro · lettura · ✕ al centro pagina (chiude e
salva) · ritorno alla Home · Libreria (griglia, filtri, ordine, pagine; dalla 4.0.0-alpha.2)
· ritorno alla stessa pagina della Libreria · Altro > File manager di KOReader · icona
casa (torna alla Home) · Altro > Impostazioni · Altro > Torna all'interfaccia nativa.

## Se qualcosa non va

- La Home non si apre o si blocca: riavvia KOReader; al riavvio successivo la guardia
  apre la libreria nativa. Poi LibriMela > Home e interfaccia > Interfaccia nativa.
- Ultima risorsa: in `koreader/settings/librimela.lua` cancella la riga `["ui_mode"] = …`.
- Manda `koreader/crash.log`.

## Ritorno alla 3.4.2

1. LibriMela > Home e interfaccia > «Interfaccia nativa» (o la Home SimpleUI).
2. Copia sopra la cartella `koreader/plugins/librimela.koplugin` della 3.4.2
   (release v3.4.2 o il tuo backup). Le impostazioni restano: le chiavi nuove
   (`ui_mode`, `home_at_start`, `home_daily_goal_min`) vengono ignorate dalla 3.4.2.
3. Riattiva SimpleUI in Gestione plugin se lo usavi, riavvia.

Libri, avanzamento, note, segnalibri, statistiche e libreria di Tascabile non vengono
toccati dall'alpha (legge solo).
