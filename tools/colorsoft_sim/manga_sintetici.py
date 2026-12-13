"""Synthetic manga for the Colorsoft simulation (4.10.30, review of 4.10.29, N1).

python -I tools/colorsoft_sim/manga_sintetici.py OUT_DIR

Plain Python (PNG written with zlib), no copyrighted content. Writes:
- manga-seppia.cbz: a colour cover, then 7 pages of yellowed paper (236,229,218) with
  black ink, panels, text lines and a grey screentone, as a scanned manga;
- manga-seppia-misto.cbz: the same, with page 5 in colour (a red and a blue picture
  inside the first panel), to check that a colour page is still seen;
- manga-seppia-forte.cbz: strong sepia paper (230,200,160), no colour cover.
4.10.31 (review of 4.10.30):
- manga-pastello.cbz (R2): yellowed paper, each page with its panels filled with one
  light colour (sky blue, pink, mint, lavender, peach, lemon, then four different
  panels): every page must stay in colour;
- fumetto-colori.cbz (R1): eight colour pages, to count the renders per page.
4.10.32 (review of 4.10.31):
- manga-carte.cbz (S2): manga pages on bluish, grey-blue, pinkish, dark sepia, white,
  yellowed and two light cool papers: every page must stay grey;
- manga-pallido.cbz (S1): pale pink panels (255,228,232) after colour and grey pages:
  the same verdict on both frames of a page;
- manga-alternato.cbz (S3): colour and grey pages one after the other.
4.10.34 (review of 4.10.33, T1: the prudent rule):
- manga-bande.cbz: pages of 1500x2100 (ratio 0.714, as a tankobon scan) on sepia, aged,
  dark sepia, bluish, grey-blue, pinkish, yellowed and white paper: with the zoom «Pagina
  intera» the screen (0.75) leaves white bands at the sides; every page must stay grey;
- manga-bordi.cbz: the same papers with the white border of a scanner (3% on four sides,
  on the right, on the right and below, 5% on the right) or a black one: every page grey;
- fumetto-bande.cbz: colour pages of 1500x2100: every page must stay in colour.
Note (4.10.34): with the prudent rule manga-pastello's pages with one light colour may be
grey (L-05); the page with four panels and fumetto-colori stay in colour.
"""
import os
import struct
import sys
import zipfile
import zlib

W, H = 1072, 1448
PAPER = (236, 229, 218)
SEPIA = (230, 200, 160)
INK = (28, 26, 24)
TONE = (120, 116, 110)
PASTELS = [(150, 200, 240), (255, 205, 215), (200, 235, 210), (220, 210, 240), (250, 215, 185), (250, 240, 170)]
PANELS4 = [(170, 210, 240), (250, 200, 210), (200, 235, 200), (250, 240, 210)]
PAPERS = [(205, 218, 240), (215, 225, 242), (245, 222, 212), (220, 180, 130), (252, 252, 250), PAPER,
          (240, 244, 252), (228, 234, 245)]
PALE = (255, 228, 232)
BANDED = [SEPIA, (235, 225, 205), (220, 180, 130), (205, 218, 240), (215, 225, 242), (245, 222, 212), PAPER, (252, 252, 250)]


class Img:
    def __init__(self, bg, w=None, h=None):
        self.w, self.h = w or W, h or H
        self.px = bytearray(bytes(bg) * (self.w * self.h))

    def rect(self, x0, y0, x1, y1, c):
        x0, x1 = max(0, x0), min(self.w, x1)
        row = bytes(c) * (x1 - x0)
        for y in range(max(0, y0), min(self.h, y1)):
            o = (y * self.w + x0) * 3
            self.px[o:o + len(row)] = row

    def frame(self, x0, y0, x1, y1, c, t):
        self.rect(x0, y0, x1, y0 + t, c)
        self.rect(x0, y1 - t, x1, y1, c)
        self.rect(x0, y0, x0 + t, y1, c)
        self.rect(x1 - t, y0, x1, y1, c)

    def disc(self, cx, cy, r, c, inner=0):
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                d = (x - cx) ** 2 + (y - cy) ** 2
                if inner * inner <= d <= r * r and 0 <= x < self.w and 0 <= y < self.h:
                    o = (y * self.w + x) * 3
                    self.px[o:o + 3] = bytes(c)

    def png(self):
        w, h = self.w, self.h
        raw = b"".join(b"\x00" + bytes(self.px[y * w * 3:(y + 1) * w * 3]) for y in range(h))

        def chunk(t, d):
            return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
        return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


def cover():
    im = Img((30, 70, 160))
    im.rect(80, 120, W - 80, 700, (220, 60, 40))
    im.disc(540, 1000, 240, (250, 200, 40))
    im.rect(80, 1290, W - 80, 1380, (240, 240, 235))
    return im


def page(paper, n, colour=False, fills=None, size=None, border=None):
    w, h = size or (W, H)
    im = Img(paper, w, h)
    sc = w / W  # panels scaled with the page

    def s(v):
        return int(v * sc)
    panels = [(s(60), s(60), w - s(60), s(520)), (s(60), s(560), w // 2 - s(20), s(1000)),
              (w // 2 + s(20), s(560), w - s(60), s(1000)), (s(60), s(1040), w - s(60), h - s(60))]
    for i, (x0, y0, x1, y1) in enumerate(panels):
        if fills:  # a light colour filling the panel
            im.rect(x0, y0, x1, y1, fills[i % len(fills)])
        im.frame(x0, y0, x1, y1, INK, 6)
        if not fills and (i + n) % 2 == 0:  # screentone
            for y in range(y0 + 20, y1 - 20, 12):
                for x in range(x0 + 20, x1 - 20, 12):
                    im.rect(x, y, x + 5, y + 5, TONE)
        im.disc(x0 + 120, y0 + 120, 80, INK, inner=74)  # a head
        for k in range(4):  # text lines
            yy = y0 + 230 + k * 40
            if yy < y1 - 30:
                im.rect(x0 + 40, yy, min(x1 - 40, x0 + 420), yy + 8, INK)
    if colour:
        im.rect(s(120), s(120), s(600), s(460), (200, 40, 40))
        im.rect(s(620), s(120), w - s(120), s(460), (40, 90, 200))
    if border:  # a scanner's border: (colour, share of the side, sides among "lrtb")
        c, share, sides = border
        bw, bh = int(w * share), int(h * share)
        if "l" in sides:
            im.rect(0, 0, bw, h, c)
        if "r" in sides:
            im.rect(w - bw, 0, w, h, c)
        if "t" in sides:
            im.rect(0, 0, w, bh, c)
        if "b" in sides:
            im.rect(0, h - bh, w, h, c)
    return im


def write(path, pages):
    with zipfile.ZipFile(path, "w", zipfile.ZIP_STORED) as z:
        for i, im in enumerate(pages):
            z.writestr("%03d.png" % (i + 1), im.png())


def main(out):
    os.makedirs(out, exist_ok=True)
    write(os.path.join(out, "manga-seppia.cbz"), [cover()] + [page(PAPER, n) for n in range(2, 9)])
    write(os.path.join(out, "manga-seppia-misto.cbz"), [cover()] + [page(PAPER, n, colour=(n == 5)) for n in range(2, 9)])
    write(os.path.join(out, "manga-seppia-forte.cbz"), [page(SEPIA, n) for n in range(1, 9)])
    write(os.path.join(out, "manga-pastello.cbz"), [cover()] + [page(PAPER, n, fills=[c]) for n, c in enumerate(PASTELS, 2)]
          + [page(PAPER, 8, fills=PANELS4)])
    write(os.path.join(out, "manga-carte.cbz"), [page(pp, n) for n, pp in enumerate(PAPERS, 1)])
    write(os.path.join(out, "manga-pallido.cbz"), [cover(), page(PAPER, 2, fills=[PALE]), page(PAPER, 3, colour=True),
          page(PAPER, 4, fills=[PALE]), page(PAPER, 5), page(PAPER, 6), page(PAPER, 7, fills=[PALE]), page(PAPER, 8)])
    write(os.path.join(out, "manga-alternato.cbz"), [cover() if n == 1 else page(PAPER, n, colour=(n % 2 == 1)) for n in range(1, 9)])
    write(os.path.join(out, "fumetto-colori.cbz"), [cover()] + [page(PAPER, n, colour=True, fills=[PASTELS[n % 6]]) for n in range(2, 9)])
    big = (1500, 2100)
    write(os.path.join(out, "manga-bande.cbz"), [page(pp, n, size=big) for n, pp in enumerate(BANDED, 1)])
    white, black = (252, 252, 250), (12, 12, 12)
    borders = [(white, 0.03, "lrtb"), (white, 0.03, "r"), (white, 0.03, "rb"), (white, 0.05, "r"),
               (black, 0.03, "lrtb"), (white, 0.03, "lrtb"), (white, 0.03, "rb"), (white, 0.05, "r")]
    write(os.path.join(out, "manga-bordi.cbz"), [page(pp, n, border=borders[n - 1]) for n, pp in enumerate(BANDED, 1)])
    write(os.path.join(out, "fumetto-bande.cbz"), [page(PAPER, n, colour=True, fills=[PASTELS[n % 6]], size=big) for n in range(1, 9)])


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
