"""Build "Calibrazione Apple Books.epub": a small EPUB 3 used on the Kindle
Colorsoft to calibrate themes, Seppia E-Ink levels, fonts, highlights,
hyphenation and ghosting (phase 8, docs/archivio/09-checklist-test.md).

Only the Python standard library is used. Text: original sentences written
for this project + the opening of "I promessi sposi" (A. Manzoni, 1840,
public domain).

Usage: python -I tools/make_calibration_epub.py <output.epub>
"""
import sys
import uuid
import zipfile
from datetime import datetime, timezone

THEMES = [
    ("Originale", "#FFFFFF", "#1C1C1C"), ("Seppia (pagina bianca + luce calda)", "#FFFFFF", "#1C1C1C"),
    ("Quiete", "#EBEBEB", "#2E2E2E"), ("Grigio", "#D6D6D6", "#222222"),
    ("Focus", "#FFFFFF", "#000000"), ("Notte", "#1C1C1C", "#E6E6E6"), ("Nero", "#000000", "#FFFFFF"),
]
WARMTH_LEVELS = [35, 50, 65, 80, 95]
HIGHLIGHTS = [
    ("Giallo", "#FFE36E", "#FFCC00"), ("Verde", "#A8E6A1", "#6FD86A"),
    ("Blu", "#A8D1FF", "#5AAEFF"), ("Rosa", "#FFB3CF", "#FF77AA"), ("Viola", "#D6BBFB", "#B784FF"),
]
FONTS = ["Literata", "Charis SIL", "Source Serif 4", "Gelasio", "EB Garamond",
         "Libre Baskerville", "Inter", "Noto Serif", "Noto Sans"]

MANZONI = ("Quel ramo del lago di Como, che volge a mezzogiorno, tra due catene non "
           "interrotte di monti, tutto a seni e a golfi, a seconda dello sporgere e del "
           "rientrare di quelli, vien, quasi a un tratto, a ristringersi, e a prender corso "
           "e figura di fiume, tra un promontorio a destra, e un’ampia costiera dall’altra parte.")
SAMPLE = ("«Leggere su carta» non è soltanto una questione di colore: è l’equilibrio fra "
          "il chiarore della pagina, la nitidezza dei tratti e il ritmo delle righe. "
          "Precipitevolissimevolmente, l’occhio scorre; perché qualità, città, più, così "
          "e però devono restare leggibili anche a 7 punti. 0123456789 — fi fl ffi — "
          "àèéìòù ÀÈÉÌÒÙ ’ “ ” « » …")


def xhtml(title, body, css=True):
    link = '<link rel="stylesheet" type="text/css" href="style.css"/>' if css else ""
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" lang="it" xml:lang="it">
<head><meta charset="UTF-8"/><title>{title}</title>{link}</head>
<body>
{body}
</body>
</html>
"""


CSS = """
body { margin: 0; }
p { text-indent: 1.2em; margin: 0; }
.noindent { text-indent: 0; }
.patch { border: 1px solid #888888; margin: 0.4em 0; padding: 0.6em 0.8em; text-indent: 0; }
.ramp span { display: inline-block; width: 9%; height: 2.2em; border: 1px solid #888888; }
.mark { padding: 0 0.15em; }
.fontname { font-family: "Inter", sans-serif; font-size: 0.75em; text-indent: 0; margin-top: 1em; }
.lines p { text-indent: 0; border-bottom: 1px solid #000000; margin-bottom: 0.5em; }
"""


def chapters():
    ch = []
    ch.append(("Come usare questo libro", f"""
<h1>Come usare questo libro</h1>
<p class="noindent">Questo EPUB serve a calibrare <b>LibriMela</b> sul Kindle Colorsoft.
Fotografa ogni pagina con luce frontale a un valore fisso (annotalo), alla stessa distanza,
senza flash, e confronta le foto con i valori nella checklist.</p>
<p>Capitolo 2: campioni dei temi. Capitolo 3: Seppia a luce calda. Capitolo 4: font.
Capitolo 5: evidenziazioni. Capitolo 6: sillabazione italiana. Capitolo 7: scala di grigi e ghosting.</p>
<p>{SAMPLE}</p>
"""))
    patches = "\n".join(
        f'<div class="patch" style="background-color:{bg};color:{fg}"><b>{n}</b> — sfondo {bg}, testo {fg}. {MANZONI[:120]}…</div>'
        for n, bg, fg in THEMES)
    ch.append(("Temi", f"<h1>Campioni dei temi</h1>\n<p class=\"noindent\">Riquadri statici in grigi neutri (sicuri per il refresh del Colorsoft). "
                         f"Il tema attivo colora lo sfondo della pagina intorno.</p>\n{patches}"))
    lv = "".join(f"<li>Livello {i}: calore {w}</li>" for i, w in enumerate(WARMTH_LEVELS, 1))
    ch.append(("Seppia", f"""<h1>Seppia a luce calda</h1>
<p class="noindent">Sul Kindle Colorsoft una pagina colorata fa lampeggiare lo schermo a ogni cambio pagina.
Per questo la Seppia tiene la pagina <b>bianca</b> e usa la <b>luce frontale calda</b>, come i Kindle Amazon.</p>
<p>Nel pannello «Aa» scegli Seppia e prova «Calore −» e «Calore +» su questa pagina, a luce bassa e alta:</p>
<ul>{lv}</ul>
<p>{SAMPLE}</p>"""))
    fonts = "\n".join(
        f'<p class="fontname">{f}</p>\n<p style="font-family:\'{f}\'">{MANZONI} <i>Corsivo: {SAMPLE[:60]}</i> <b>Grassetto.</b></p>'
        for f in FONTS)
    ch.append(("Font", f"<h1>Confronto dei font</h1>\n<p class=\"noindent\">Se un font non è installato, KOReader usa quello predefinito: "
                        f"verifica che i nomi corrispondano.</p>\n{fonts}"))
    hl = "\n".join(
        f'<p class="noindent"><span class="mark" style="background-color:{a}">{n} Apple {a}</span> · '
        f'<span class="mark" style="background-color:{e}">{n} E-Ink {e}</span></p>'
        for n, a, e in HIGHLIGHTS)
    ch.append(("Evidenziazioni", f"<h1>Colori delle evidenziazioni</h1>\n{hl}\n<p>Prova anche a evidenziare questa frase "
                                  f"con ognuno dei colori dal menu di selezione: {SAMPLE}</p><p class=\"noindent\">Nota: i colori sulla pagina "
                                  f"possono far lampeggiare il Colorsoft al cambio pagina (comportamento del pannello).</p>"))
    long_words = ("Sillabazione: costituzionalissimamente, internazionalizzazione, "
                  "precipitevolissimevolmente, sovrapproduzione, elettroencefalogramma, "
                  "psiconeuroendocrinoimmunologia, controrivoluzionario, disarmonicamente.")
    ch.append(("Sillabazione", f"<h1>Sillabazione italiana</h1>\n<p>{long_words} {MANZONI}</p>\n<p>{long_words} {SAMPLE}</p>"))
    ramp = "".join(f'<span style="background-color:#{v:02X}{v:02X}{v:02X}"></span>' for v in range(0, 256, 28))
    ch.append(("Grigi e ghosting", f"""<h1>Scala di grigi e ghosting</h1>
<p class="noindent">Dieci tonalità dal nero al bianco: devono essere tutte distinguibili.</p>
<div class="ramp patch">{ramp}</div>
<div class="lines">{''.join('<p>Riga di prova per il ghosting — sfoglia avanti e indietro dieci volte.</p>' for _ in range(6))}</div>
<p class="noindent">Dopo dieci cambi pagina, la pagina precedente non deve restare visibile in trasparenza.
Se resta, riduci «Refresh completo ogni N pagine» (Impostazioni &gt; Schermo).</p>"""))
    return ch


def fixed_time():
    """SOURCE_DATE_EPOCH, else the last commit's time, else 1980-01-01 (UTC)."""
    import os
    import subprocess
    import time
    epoch = os.environ.get("SOURCE_DATE_EPOCH")
    if not epoch:
        try:
            here = os.path.dirname(os.path.abspath(__file__))
            epoch = subprocess.check_output(["git", "-C", here, "log", "-1", "--format=%ct"],
                                            stderr=subprocess.DEVNULL).decode().strip()
        except (OSError, subprocess.CalledProcessError):
            epoch = None
    if not epoch:
        return (1980, 1, 1, 0, 0, 0)
    t = time.gmtime(int(epoch))
    return (max(t.tm_year, 1980), t.tm_mon, t.tm_mday, t.tm_hour, t.tm_min, t.tm_sec - t.tm_sec % 2)


def build(out):
    # reproducible build (4.10.7): stable identifier (KOReader keeps the progress across
    # versions) and the time of SOURCE_DATE_EPOCH / last commit, never the clock
    book_id = f"urn:uuid:{uuid.uuid5(uuid.NAMESPACE_URL, 'https://github.com/DarkDragonkz/LibriMela/calibrazione')}"
    stamp = fixed_time()
    now = datetime(*stamp, tzinfo=timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    def ws(z, name, data, compress_type=None):
        info = zipfile.ZipInfo(name, stamp)
        info.create_system = 3  # same bytes on Windows and on the CI (Linux)
        info.compress_type = z.compression if compress_type is None else compress_type
        info.external_attr = 0o100644 << 16
        z.writestr(info, data)
    chs = chapters()
    with zipfile.ZipFile(out, "w") as z:
        mt = zipfile.ZipInfo("mimetype", stamp)
        mt.create_system = 3
        mt.external_attr = 0o100644 << 16
        z.writestr(mt, "application/epub+zip", compress_type=zipfile.ZIP_STORED)
        ws(z, "META-INF/container.xml", """<?xml version="1.0" encoding="UTF-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
<rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles>
</container>""", compress_type=zipfile.ZIP_DEFLATED)
        ws(z, "OEBPS/style.css", CSS, compress_type=zipfile.ZIP_DEFLATED)
        manifest, spine, nav = [], [], []
        for i, (title, body) in enumerate(chs, 1):
            name = f"cap{i:02d}.xhtml"
            ws(z, "OEBPS/" + name, xhtml(title, body), compress_type=zipfile.ZIP_DEFLATED)
            manifest.append(f'<item id="c{i}" href="{name}" media-type="application/xhtml+xml"/>')
            spine.append(f'<itemref idref="c{i}"/>')
            nav.append(f'<li><a href="{name}">{title}</a></li>')
        ws(z, "OEBPS/nav.xhtml", xhtml("Indice", '<nav epub:type="toc" id="toc"><h1>Indice</h1><ol>'
                                            + "".join(nav) + "</ol></nav>", css=False),
                   compress_type=zipfile.ZIP_DEFLATED)
        ws(z, "OEBPS/content.opf", f"""<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="bookid" xml:lang="it">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
<dc:identifier id="bookid">{book_id}</dc:identifier>
<dc:title>Calibrazione Apple Books</dc:title>
<dc:creator>LibriMela for KOReader</dc:creator>
<dc:language>it</dc:language>
<meta property="dcterms:modified">{now}</meta>
</metadata>
<manifest>
<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
<item id="css" href="style.css" media-type="text/css"/>
{chr(10).join(manifest)}
</manifest>
<spine>{''.join(spine)}</spine>
</package>""", compress_type=zipfile.ZIP_DEFLATED)


if __name__ == "__main__":
    build(sys.argv[1])
    print("ok", sys.argv[1])
