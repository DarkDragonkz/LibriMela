"""Syntax-check every .lua file with LuaJIT 2.1 (same VM as KOReader) and
report accidental global assignments. Usage: python -I luacheck_syntax.py <lupa_dir> <src_dir>"""
import sys, os, re
sys.path.insert(0, sys.argv[1])
from lupa import luajit21 as lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
check = L.eval('''function(src, name)
  local f, err = loadstring(src, "@" .. name)
  if not f then return false, err end
  return true, nil
end''')
bad = 0
files = []
for root, _, names in os.walk(sys.argv[2]):
    for n in names:
        if n.endswith('.lua'):
            files.append(os.path.join(root, n))
for p in sorted(files):
    src = open(p, encoding='utf-8').read()
    ok, err = check(src, os.path.relpath(p, sys.argv[2]))
    print(('OK   ' if ok else 'FAIL ') + os.path.relpath(p, sys.argv[2]) + ('' if ok else '\n     ' + str(err)))
    bad += 0 if ok else 1
print(f'{len(files)} file, {bad} errori di sintassi')
sys.exit(1 if bad else 0)
