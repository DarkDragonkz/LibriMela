# Componenti di terze parti

LibriMela è distribuito con licenza GPL-3.0-or-later (`LICENSE`). Il pacchetto contiene anche i
componenti elencati qui, ciascuno con la propria licenza.

## Font (cartella `koreader/fonts/applebooks/`)

Tutti con licenza **SIL Open Font License 1.1**. Il testo della licenza e le note di copyright sono
nel file `OFL.txt` (o `LICENSE.txt`) accanto a ogni font.

| Famiglia | Cartella | Copyright |
|---|---|---|
| Literata | `literata/` | The Literata Project Authors (github.com/googlefonts/literata) |
| Charis SIL | `charis/` | SIL International |
| Source Serif 4 | `source-serif-4/` | The Source Serif 4 Project Authors (github.com/adobe-fonts/source-serif) |
| Gelasio | `gelasio/` | The Gelasio Project Authors (github.com/SorkinType/Gelasio) |
| EB Garamond | `eb-garamond/` | The EB Garamond Project Authors (github.com/octaviopardo/EBGaramond12) |
| Libre Baskerville | `libre-baskerville/` | Pablo Impallari |
| Inter | `inter/` | The Inter Project Authors (github.com/rsms/inter) |

## Icone e grafica

Le icone in `koreader/plugins/librimela.koplugin/icons/` e il libro di calibrazione
(`opzionali/Calibrazione Apple Books.epub`, generato da `tools/make_calibration_epub.py`) sono
disegnati per LibriMela e distribuiti con la sua licenza. Non contengono materiali di Apple.

## Software usato ma non incluso

| Componente | Uso | Licenza |
|---|---|---|
| [KOReader](https://github.com/koreader/koreader) | piattaforma su cui gira il plugin; LibriMela usa le sue API e i suoi widget | AGPL-3.0 |
| SimpleUI | non più integrato dalla 4.10.23 (D89): se è caricato, LibriMela non apre la sua Home; nessun file di SimpleUI è incluso | del suo autore |
| Tascabile E-Ink | facoltativo: contenuti tramite le API di integrazione; nessun file di Tascabile è incluso | del suo repository |
| Bookshelf | facoltativo: il tema in `opzionali/bookshelf-theme/` è un file di configurazione di LibriMela | del suo autore |

## Strumenti di sviluppo (non inclusi nel pacchetto)

| Strumento | Uso | Licenza |
|---|---|---|
| [lupa](https://github.com/scoder/lupa) | test automatici in Python | MIT |
| [luacheck](https://github.com/lunarmodules/luacheck) | analisi statica nella CI | MIT |
| GitHub Actions `checkout`, `setup-python`, `upload-artifact`, `download-artifact` | CI e release | MIT |

## Istruzioni per gli assistenti AI (non incluse nel pacchetto)

| Componente | Uso | Licenza |
|---|---|---|
| Skill `writing-for-agents` di Matt Pocock, copiata da [mattpocock/skills@3216582](https://github.com/mattpocock/skills/tree/321658273cb1d20b76026717d027d505790106d4/skills/productivity/writing-for-agents) in `.claude/skills/writing-for-agents/` (solo `SKILL.md` e `SKILL-MECHANICS.md`) | regole per scrivere i documenti letti dagli assistenti | MIT, Copyright (c) 2026 Matt Pocock; testo in `.claude/skills/writing-for-agents/LICENSE` |

## Marchi

Apple, Apple Books e iOS sono marchi di Apple Inc. LibriMela è un progetto indipendente, non
affiliato ad Apple: i nomi compaiono solo per descrivere lo stile a cui si ispira. Kindle è un
marchio di Amazon.com, Inc.
