"""Run a test file of tools/ on LuaJIT 2.1 (KOReader's VM) through lupa.

test_librimela.lua (3.x, default) or test_standalone.lua (4.0). Both end with
error() when a check failed: the exit code is then 1, so CI fails.

Usage: python -I tools/run_tests.py <folder containing lupa> <plugin_dir> [test file in tools/, default test_librimela.lua]
"""
import os
import sys

sys.path.insert(0, sys.argv[1])
from lupa import luajit21 as lupa  # noqa: E402

plugin = os.path.abspath(sys.argv[2]).replace(os.sep, "/")
here = os.path.dirname(os.path.abspath(__file__))
L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.globals().PLUGIN_DIR = plugin
L.globals().arg = L.table(plugin)
# the plugin's .lua files (relative paths), for the checks that read every source file
files = []
for root, _dirs, names in os.walk(plugin):
    for n in names:
        if n.endswith(".lua"):
            files.append(os.path.relpath(os.path.join(root, n), plugin).replace(os.sep, "/"))
L.globals().PLUGIN_FILES = L.table(*sorted(files))
test = sys.argv[3] if len(sys.argv) > 3 else "test_librimela.lua"
with open(os.path.join(here, os.path.basename(test)), encoding="utf-8") as f:
    src = f.read()
try:
    L.execute(src)
except lupa.LuaError as e:
    # Lua's print buffers in C: flush it first, or this line lands in the middle
    # of the test output in the CI log.
    L.execute("io.stdout:flush()")
    print("LUA ERROR:", e, flush=True)
    sys.exit(1)
