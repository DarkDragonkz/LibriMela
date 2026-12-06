"""Assemble the Kindle package, the ZIP and the over-the-air update.

  dist/LibriMela-v<ver>/
      LEGGIMI-PRIMA.txt
      koreader/  -> to be merged into the Kindle's koreader/ folder
          plugins/librimela.koplugin/
          styletweaks/AppleBooks/        (same CSS as the plugin, for native use)
          fonts/applebooks/              (SIL OFL 1.1 fonts + licences)
      opzionali/
          patches/2-applebooks-covers.lua
          bookshelf-theme/Apple Books/theme/{theme.json,colours.json}
          Calibrazione Apple Books.epub
      docs/      (Italian documentation + mockups)
      LICENSE, MANIFEST-SHA256.txt

  dist/LibriMela-v<ver>.zip                full package (manual install)
  dist/librimela-update-v<ver>.zip         update read by librimela/updater.lua:
      koreader/plugins/librimela.koplugin/...  koreader/styletweaks/AppleBooks/...
  dist/librimela-update-v<ver>.zip.sha256  "<sha256>  librimela-update-v<ver>.zip"

Usage: python -I tools/build.py
"""
import hashlib
import os
import re
import shutil
import subprocess
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VERSION = "4.0.0-alpha.12"
MINIMAL = "--minimal" in sys.argv
NAME = f"LibriMela-v{VERSION}" + ("-minimal" if MINIMAL else "")

# Minimal test build: only themes + the Aa panel start enabled; everything else
# is off and can be switched on one by one from LibriMela > Avanzate > Funzioni attive.
MINIMAL_OVERRIDE = """-- Minimal test build: only reading themes and the Aa panel start enabled.
-- Switch the other features on one at a time from LibriMela > Avanzate > Funzioni attive.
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
PLUGIN = os.path.join(SRC, "koreader", "plugins", "librimela.koplugin")


def copytree(a, b):
    shutil.copytree(a, b, dirs_exist_ok=True)


def check_versions():
    """VERSION here, in _meta.lua and in main.lua must agree (the updater checks the tag against _meta)."""
    meta = open(os.path.join(PLUGIN, "_meta.lua"), encoding="utf-8").read()
    main_lua = open(os.path.join(PLUGIN, "main.lua"), encoding="utf-8").read()
    found = {
        "_meta.lua": re.search(r'version\s*=\s*"([0-9A-Za-z.\-]+)"', meta).group(1),
        "main.lua": re.search(r'local VERSION = "([0-9A-Za-z.\-]+)"', main_lua).group(1),
    }
    for where, v in found.items():
        if v != VERSION:
            sys.exit(f"Versione diversa in {where}: {v} (build.py: {VERSION})")

def build_update():
    """Plugin + style tweaks only (fonts stay as installed): small, quick to verify on the Kindle."""
    name = f"librimela-update-v{VERSION}.zip"
    zpath = os.path.join(DIST, name)
    if os.path.exists(zpath):
        os.remove(zpath)
    roots = [os.path.join("koreader", "plugins", "librimela.koplugin"), os.path.join("koreader", "styletweaks", "AppleBooks")]
    count = 0
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for root in roots:
            for base, dirs, files in os.walk(os.path.join(OUT, root)):
                dirs.sort()
                for f in sorted(files):
                    p = os.path.join(base, f)
                    z.write(p, os.path.relpath(p, OUT).replace(os.sep, "/"))
                    count += 1
    with open(zpath, "rb") as fh:
        digest = hashlib.sha256(fh.read()).hexdigest()
    with open(zpath + ".sha256", "w", encoding="utf-8", newline="\n") as fh:
        fh.write(f"{digest}  {name}\n")
    print("UPDATE:", zpath, os.path.getsize(zpath) // 1024, "KiB,", count, "file, sha256", digest[:12])

def main():
    check_versions()
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    os.makedirs(OUT)
    # 1. koreader/ tree
    copytree(os.path.join(SRC, "koreader"), os.path.join(OUT, "koreader"))
    if MINIMAL:
        with open(os.path.join(OUT, "koreader", "plugins", "librimela.koplugin", "librimela",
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
    # docs/development (checkpoints, emulator screenshots) is for development only
    shutil.copytree(os.path.join(ROOT, "docs"), os.path.join(OUT, "docs"), dirs_exist_ok=True,
                    ignore=lambda d, names: ["development"] if os.path.basename(d) == "docs" else [])
    shutil.copy2(os.path.join(ROOT, "docs", "development", "ALPHA-INSTALLAZIONE.md"),
                 os.path.join(OUT, "docs", "ALPHA-INSTALLAZIONE.md"))
    for f in ("LEGGIMI-PRIMA.txt", "LICENSE", "README.md"):
        shutil.copy2(os.path.join(ROOT, f), os.path.join(OUT, f))
    shutil.copy2(os.path.join(ROOT, "LICENSE"), os.path.join(OUT, "koreader", "plugins",
                                                             "librimela.koplugin", "LICENSE"))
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
    if not MINIMAL:
        build_update()


if __name__ == "__main__":
    main()
