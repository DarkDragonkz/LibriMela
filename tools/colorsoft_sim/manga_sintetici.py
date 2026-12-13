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


class Img:
    def __init__(self, bg):
        self.px = bytearray(bytes(bg) * (W * H))

    def rect(self, x0, y0, x1, y1, c):
        x0, x1 = max(0, x0), min(W, x1)
        row = bytes(c) * (x1 - x0)
        for y in range(max(0, y0), min(H, y1)):
            o = (y * W + x0) * 3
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
                if inner * inner <= d <= r * r and 0 <= x < W and 0 <= y < H:
                    o = (y * W + x) * 3
                    self.px[o:o + 3] = bytes(c)

    def png(self):
        raw = b"".join(b"\x00" + bytes(self.px[y * W * 3:(y + 1) * W * 3]) for y in range(H))

        def chunk(t, d):
            return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
        return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


def cover():
    im = Img((30, 70, 160))
    im.rect(80, 120, W - 80, 700, (220, 60, 40))
    im.disc(540, 1000, 240, (250, 200, 40))
    im.rect(80, 1290, W - 80, 1380, (240, 240, 235))
    return im


def page(paper, n, colour=False, fills=None):
    im = Img(paper)
    panels = [(60, 60, W - 60, 520), (60, 560, W // 2 - 20, 1000), (W // 2 + 20, 560, W - 60, 1000), (60, 1040, W - 60, H - 60)]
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
        im.rect(120, 120, 600, 460, (200, 40, 40))
        im.rect(620, 120, W - 120, 460, (40, 90, 200))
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


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
