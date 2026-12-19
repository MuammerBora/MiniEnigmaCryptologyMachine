"""src/*.asm + Enigma cekirdegi -> ../project/asm/*.asm (tek parca, Deeds-McE'ye hazir)"""
import os, sys
from gen_core import core
from matrix_gen import matrix
from dmc8asm import Assembler
from clean import clean
OUT = os.path.join(os.path.dirname(__file__), '..', 'asm')
os.makedirs(OUT, exist_ok=True)
for name in ('sender', 'receiver', 'bombe'):
    src = open(f'src/{name}.asm', encoding='utf-8').read().replace(';@@CORE@@\n', core()).replace(';@@MATRIX@@\n', matrix())
    src = clean(src)
    bad = [ (i+1, l) for i, l in enumerate(src.splitlines()) if any(ord(ch) > 127 for ch in l)]
    if bad: sys.exit(f'{name}: ASCII disi karakter {bad[:3]}')
    open(os.path.join(OUT, f'{name}.asm'), 'w', encoding='ascii', newline='\r\n').write(src)
    mem, lst = Assembler().assemble(src)
    print(f'{name:9s} {len(mem):5d} bayt  son adres {max(mem):04X}h  satir {len(src.splitlines())}')
