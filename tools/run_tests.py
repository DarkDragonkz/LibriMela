"""Run tools/test_librimela.lua on LuaJIT 2.1 (KOReader's VM) through lupa.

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
test = sys.argv[3] if len(sys.argv) > 3 else "test_librimela.lua"
with open(os.path.join(here, os.path.basename(test)), encoding="utf-8") as f:
    src = f.read()
try:
    L.execute(src)
except lupa.LuaError as e:
    print("LUA ERROR:", e)
    sys.exit(1)
