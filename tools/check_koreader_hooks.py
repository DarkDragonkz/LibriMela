"""Check that the KOReader methods LibriMela wraps still exist in a KOReader source tree.

The list is tools/koreader-hooks.txt, generated from the hook modules by
tools/test_librimela.lua. A method counts as present when the module (frontend/<path>.lua)
or one of its parent classes (Parent:extend, followed through require) defines it.
Static check on the source text: the CI job koreader-hooks runs it on every KOReader tag
of tools/koreader-versions.txt.

Usage: python -I tools/check_koreader_hooks.py <koreader source dir> [hooks file]
Exit code 1 when a method is missing.
"""
import os
import re
import sys

MAX_DEPTH = 6


def module_file(root, path):
    for base in ("frontend", ""):
        f = os.path.join(root, base, path + ".lua")
        if os.path.isfile(f):
            return f
    return None


def read(f):
    with open(f, encoding="utf-8", errors="replace") as fh:
        return fh.read()


def defines(src, method):
    m = re.escape(method)
    return re.search(r"function\s+[\w.]+[:.]" + m + r"\s*\(", src) is not None or \
        re.search(r"(?<![\w.])" + m + r"\s*=\s*function\b", src) is not None


def parents(src):
    """Require paths of the classes this module extends (Parent:extend / Parent:new)."""
    out = []
    for name in re.findall(r"=\s*([A-Za-z_]\w*)\s*:\s*extend\s*[{(]", src):
        req = re.search(r"local\s+" + re.escape(name) + r"\s*=\s*require\s*\(?\s*[\"']([^\"']+)[\"']", src)
        if req:
            out.append(req.group(1))
    return out


def has_method(root, path, method, depth=0, seen=None):
    seen = seen if seen is not None else set()
    if depth > MAX_DEPTH or path in seen:
        return False
    seen.add(path)
    f = module_file(root, path)
    if not f:
        return False
    src = read(f)
    if defines(src, method):
        return True
    return any(has_method(root, p, method, depth + 1, seen) for p in parents(src))


def main():
    root = sys.argv[1]
    here = os.path.dirname(os.path.abspath(__file__))
    hooks = sys.argv[2] if len(sys.argv) > 2 else os.path.join(here, "koreader-hooks.txt")
    missing, total = [], 0
    with open(hooks, encoding="utf-8") as fh:
        for line in fh:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            path, method = line.split()
            total += 1
            if not module_file(root, path):
                missing.append(f"{path} (module missing) {method}")
            elif not has_method(root, path, method):
                missing.append(f"{path} {method}")
    for m in missing:
        print("MISSING", m)
    print(f"{total - len(missing)}/{total} hooked methods found")
    sys.exit(1 if missing else 0)


if __name__ == "__main__":
    main()
