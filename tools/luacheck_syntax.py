"""Syntax-check every .lua file with LuaJIT 2.1 (same VM as KOReader) and
report accidental global assignments. Usage: python -I luacheck_syntax.py <lupa_dir> <src_dir>

Globals (4.10.6): the compiled bytecode is read with jit.util, every function
included; a GSET (assignment to a global) fails the check. The opcodes are found
by compiling three tiny chunks, not hard-coded, so another LuaJIT build still works.
Reading a global is allowed (KOReader's own: G_reader_settings, ...)."""
import sys, os
sys.path.insert(0, sys.argv[1])
from lupa import luajit21 as lupa
L = lupa.LuaRuntime(unpack_returned_tuples=True)
check = L.eval('''function(src, name)
  local f, err = loadstring(src, "@" .. name)
  if not f then return false, err end
  local ok_ju, ju = pcall(require, "jit.util")
  if not ok_ju then return true, nil end
  -- calibration: the opcode a chunk uses that a plain "return" does not
  local function ops(code)
    local fn, set = loadstring(code), {}
    local fi = ju.funcinfo(fn)
    for pc = 1, fi.bytecodes - 1 do
      local ins = ju.funcbc(fn, pc)
      if ins then set[ins % 256] = true end
    end
    return set
  end
  local function only(code, base)
    for op in pairs(ops(code)) do if not base[op] then return op end end
  end
  local base = ops("return")
  local GSET = only("GLOBAL_X = 1", base)
  local FNEW = only("local _ = function() end", base)
  local found = {}
  local function walk(fn)
    local fi = ju.funcinfo(fn)
    for pc = 1, fi.bytecodes - 1 do
      local ins = ju.funcbc(fn, pc)
      if not ins then break end
      local op, d = ins % 256, math.floor(ins / 65536)
      if op == GSET then
        found[#found + 1] = tostring(ju.funck(fn, -d - 1)) .. " (riga " .. tostring(ju.funcinfo(fn, pc).currentline) .. ")"
      elseif op == FNEW then
        walk(ju.funck(fn, -d - 1))
      end
    end
  end
  walk(f)
  if #found > 0 then return false, "assegnazione a variabile globale: " .. table.concat(found, ", ") end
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
print(f'{len(files)} file, {bad} errori (sintassi o globali)')
sys.exit(1 if bad else 0)
