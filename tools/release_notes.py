"""Print the CHANGELOG.md section of one version (the release notes).

The Kindle shows the first lines of these notes before asking to update.
Usage: python -I tools/release_notes.py 3.0.0
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def section(version):
    out, inside = [], False
    with open(os.path.join(ROOT, "CHANGELOG.md"), encoding="utf-8") as fh:
        for line in fh:
            if line.startswith("## "):
                if inside:
                    break
                inside = line[3:].strip().split(" ")[0] == version
                continue
            if inside:
                out.append(line.rstrip("\n"))
    text = "\n".join(out).strip()
    if not text:
        sys.exit(f"Nessuna sezione '## {version}' in CHANGELOG.md")
    return text


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    print(section(sys.argv[1]))
