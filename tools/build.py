"""Assemble the Kindle package and the ZIP.

  dist/AppleBooks-KOReader-v<ver>/
      LEGGIMI-PRIMA.txt
      koreader/  -> to be merged into the Kindle's koreader/ folder
          plugins/applebooks-experience.koplugin/
          styletweaks/AppleBooks/        (same CSS as the plugin, for native use)
          fonts/applebooks/              (SIL OFL 1.1 fonts + licences)
      opzionali/
          patches/2-applebooks-covers.lua
          bookshelf-theme/Apple Books/theme/{theme.json,colours.json}
          Calibrazione Apple Books.epub
      docs/      (Italian documentation + mockups)
      LICENSE, MANIFEST-SHA256.txt

Usage: python -I tools/build.py
"""
import hashlib
import os
import shutil
import subprocess
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VERSION = "2.2.1"
MINIMAL = "--minimal" in sys.argv
NAME = f"AppleBooks-KOReader-v{VERSION}" + ("-minimal" if MINIMAL else "")

# Minimal test build: only themes + the Aa panel start enabled; everything else
# is off and can be switched on one by one from Apple Books > Funzioni attive.
MINIMAL_OVERRIDE = """-- Minimal test build: only reading themes and the Aa panel start enabled.
-- Switch the other features on one at a time from Apple Books > Funzioni attive.
return {
    feature_themes = true,
    feature_typography_css = false,
    feature_footer = false,
    feature_header = false,
    feature_ribbon = false,
    feature_selection_menu = false,
    feature_comic_guard = false,
    feature_calm_images = false,
}
"""
SRC = os.path.join(ROOT, "src")
DIST = os.path.join(ROOT, "dist")
OUT = os.path.join(DIST, NAME)
PLUGIN = os.path.join(SRC, "koreader", "plugins", "applebooks-experience.koplugin")


def copytree(a, b):
    shutil.copytree(a, b, dirs_exist_ok=True)


def main():
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    os.makedirs(OUT)
    # 1. koreader/ tree
    copytree(os.path.join(SRC, "koreader"), os.path.join(OUT, "koreader"))
    if MINIMAL:
        with open(os.path.join(OUT, "koreader", "plugins", "applebooks-experience.koplugin", "abx",
                               "defaults_override.lua"), "w", encoding="utf-8", newline="\n") as fh:
            fh.write(MINIMAL_OVERRIDE)
    # 2. style tweaks for native use = exact copy of the plugin CSS
    st = os.path.join(OUT, "koreader", "styletweaks", "AppleBooks")
    os.makedirs(st, exist_ok=True)
    for f in sorted(os.listdir(os.path.join(PLUGIN, "css"))):
        if f.endswith(".css"):
            shutil.copy2(os.path.join(PLUGIN, "css", f), os.path.join(st, f))
    # 3. optional parts
    copytree(os.path.join(SRC, "opzionali"), os.path.join(OUT, "opzionali"))
    subprocess.check_call([sys.executable, "-I", os.path.join(ROOT, "tools", "make_calibration_epub.py"),
                           os.path.join(OUT, "opzionali", "Calibrazione Apple Books.epub")])
    # 4. docs + root files
    copytree(os.path.join(ROOT, "docs"), os.path.join(OUT, "docs"))
    for f in ("LEGGIMI-PRIMA.txt", "LICENSE", "README.md"):
        shutil.copy2(os.path.join(ROOT, f), os.path.join(OUT, f))
    shutil.copy2(os.path.join(ROOT, "LICENSE"), os.path.join(OUT, "koreader", "plugins",
                                                             "applebooks-experience.koplugin", "LICENSE"))
    # 5. manifest
    lines = []
    for base, _, files in os.walk(OUT):
        for f in sorted(files):
            p = os.path.join(base, f)
            rel = os.path.relpath(p, OUT).replace(os.sep, "/")
            with open(p, "rb") as fh:
                lines.append(f"{hashlib.sha256(fh.read()).hexdigest()}  {rel}")
    lines.sort(key=lambda s: s.split("  ", 1)[1])
    with open(os.path.join(OUT, "MANIFEST-SHA256.txt"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines) + "\n")
    # 6. zip (forward slashes, folders included)
    zpath = os.path.join(DIST, NAME + ".zip")
    if os.path.exists(zpath):
        os.remove(zpath)
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for base, dirs, files in os.walk(OUT):
            dirs.sort()
            rel_dir = os.path.relpath(base, DIST).replace(os.sep, "/")
            z.write(base, rel_dir + "/")
            for f in sorted(files):
                p = os.path.join(base, f)
                z.write(p, os.path.relpath(p, DIST).replace(os.sep, "/"))
    print("ZIP:", zpath, os.path.getsize(zpath) // 1024, "KiB,", len(lines), "file")


if __name__ == "__main__":
    main()
