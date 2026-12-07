## Cosa cambia

<!-- Una frase per chi usa LibriMela, poi i dettagli tecnici. -->

## Dove è stata provata

- [ ] test automatici (3.x e 4.x) e `luacheck src tools` senza avvisi
- [ ] emulatore di KOReader (allega le foto prima/dopo, con contenuti di prova)
- [ ] dispositivo reale: quale

Lascia vuote le caselle delle prove non fatte.

## Controlli

- [ ] nessuna modifica al core di KOReader; eventuali hook reversibili, idempotenti e in `pcall`
- [ ] libri, avanzamento, note, segnalibri e statistiche non vengono scritti
- [ ] `CHANGELOG.md` aggiornato se la modifica si vede sul dispositivo
- [ ] nessun dato personale, credenziale o pagina di libro protetto nei file
