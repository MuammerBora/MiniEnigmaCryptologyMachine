"""Kucuk DMC8 assembler (test amacli).

Sadece Deeds DMC8 komut setinde bulunan komutlari kabul eder (JR, DJNZ, IM,
RETI, EXX, blok komutlari yok). Sozdizimi Deeds-McE ile ayni tutuldu:
  ETIKET:  KOMUT  operand   ; yorum
  ISIM     EQU    deger
  ORG / DB / DW
Sayi: 123 (onlu), 0FFh (onaltili), 0101b (ikili). Ifade (A+1 gibi) KABUL EDILMEZ,
cunku Deeds-McE'de desteklenip desteklenmedigi belirsiz.
"""
import re
import sys

R8 = {'B': 0, 'C': 1, 'D': 2, 'E': 3, 'H': 4, 'L': 5, '(HL)': 6, 'A': 7}
RP = {'BC': 0, 'DE': 1, 'HL': 2, 'SP': 3}
RP_PUSH = {'BC': 0, 'DE': 1, 'HL': 2, 'AF': 3}
CC = {'NZ': 0, 'Z': 1, 'NC': 2, 'C': 3, 'PO': 4, 'PE': 5, 'P': 6, 'M': 7}
ALU = {'ADD': 0, 'ADC': 1, 'SUB': 2, 'SBC': 3, 'AND': 4, 'XOR': 5, 'OR': 6, 'CP': 7}
ROT = {'RLC': 0, 'RRC': 1, 'RL': 2, 'RR': 3, 'SLA': 4, 'SRA': 5, 'SRL': 7}
SIMPLE = {'NOP': [0x00], 'HALT': [0x76], 'DI': [0xF3], 'EI': [0xFB], 'RET': [0xC9],
          'RLCA': [0x07], 'RRCA': [0x0F], 'RLA': [0x17], 'RRA': [0x1F],
          'CPL': [0x2F], 'SCF': [0x37], 'CCF': [0x3F], 'NEG': [0xED, 0x44],
          'DAA': [0x27]}


class AsmError(Exception):
    pass


def parse_num(tok):
    t = tok.strip().upper()
    if re.fullmatch(r'[0-9][0-9A-F]*H', t):
        return int(t[:-1], 16)
    if re.fullmatch(r'[01]+B', t):
        return int(t[:-1], 2)
    if re.fullmatch(r'[0-9]+', t):
        return int(t)
    return None


def split_ops(s):
    return [o.strip().upper() for o in s.split(',')] if s.strip() else []


class Assembler:
    def __init__(self):
        self.sym = {}

    def val(self, tok, final):
        n = parse_num(tok)
        if n is not None:
            return n
        if not re.fullmatch(r'[A-Z_][A-Z0-9_]*', tok):
            raise AsmError(f'ifade desteklenmiyor: {tok}')
        if tok in self.sym:
            return self.sym[tok]
        if final:
            raise AsmError(f'tanimsiz sembol: {tok}')
        return 0

    def encode(self, mn, ops, final):
        v = lambda t: self.val(t, final)
        n8 = lambda t: [v(t) & 0xFF]
        n16 = lambda t: [v(t) & 0xFF, (v(t) >> 8) & 0xFF]
        ind = lambda t: t.startswith('(') and t.endswith(')')
        inner = lambda t: t[1:-1].strip()
        if mn in SIMPLE and not ops:
            return SIMPLE[mn]
        if mn == 'RET' and len(ops) == 1:
            return [0xC0 | CC[ops[0]] << 3]
        if mn == 'LD':
            d, s = ops
            if d in R8 and s in R8 and not (d == '(HL)' and s == '(HL)'):
                return [0x40 | R8[d] << 3 | R8[s]]
            if d == 'A' and s in ('(BC)', '(DE)'):
                return [0x0A if s == '(BC)' else 0x1A]
            if s == 'A' and d in ('(BC)', '(DE)'):
                return [0x02 if d == '(BC)' else 0x12]
            if d == 'A' and ind(s):
                return [0x3A] + n16(inner(s))
            if s == 'A' and ind(d):
                return [0x32] + n16(inner(d))
            if d == 'HL' and ind(s):
                return [0x2A] + n16(inner(s))
            if s == 'HL' and ind(d):
                return [0x22] + n16(inner(d))
            if d == 'SP' and s == 'HL':
                return [0xF9]
            if d in RP and not ind(s):
                return [0x01 | RP[d] << 4] + n16(s)
            if d in R8 and not ind(s):
                return [0x06 | R8[d] << 3] + n8(s)
        if mn in ('PUSH', 'POP') and ops[0] in RP_PUSH:
            return [(0xC5 if mn == 'PUSH' else 0xC1) | RP_PUSH[ops[0]] << 4]
        if mn == 'EX' and ops == ['DE', 'HL']:
            return [0xEB]
        if mn == 'ADD' and len(ops) == 2 and ops[0] == 'HL' and ops[1] in RP:
            return [0x09 | RP[ops[1]] << 4]
        if mn in ALU:
            if mn in ('ADD', 'ADC', 'SBC'):
                if len(ops) != 2 or ops[0] != 'A':
                    raise AsmError(f'{mn} A,x bicimi gerekli')
                s = ops[1]
            else:
                if len(ops) != 1:
                    raise AsmError(f'{mn} x bicimi gerekli')
                s = ops[0]
            if s in R8:
                return [0x80 | ALU[mn] << 3 | R8[s]]
            return [0xC6 | ALU[mn] << 3] + n8(s)
        if mn in ('INC', 'DEC') and len(ops) == 1:
            o = ops[0]
            if o in R8:
                return [(0x04 if mn == 'INC' else 0x05) | R8[o] << 3]
            if o in RP:
                return [(0x03 if mn == 'INC' else 0x0B) | RP[o] << 4]
        if mn == 'JP':
            if ops == ['(HL)']:
                return [0xE9]
            if len(ops) == 1:
                return [0xC3] + n16(ops[0])
            return [0xC2 | CC[ops[0]] << 3] + n16(ops[1])
        if mn == 'CALL':
            if len(ops) == 1:
                return [0xCD] + n16(ops[0])
            return [0xC4 | CC[ops[0]] << 3] + n16(ops[1])
        if mn in ROT and len(ops) == 1 and ops[0] in R8:
            return [0xCB, ROT[mn] << 3 | R8[ops[0]]]
        if mn in ('BIT', 'RES', 'SET') and len(ops) == 2 and ops[1] in R8:
            b = v(ops[0])
            base = {'BIT': 0x40, 'RES': 0x80, 'SET': 0xC0}[mn]
            return [0xCB, base | b << 3 | R8[ops[1]]]
        if mn == 'IN' and ops[1] == '(C)' and ops[0] in R8 and ops[0] != '(HL)':
            return [0xED, 0x40 | R8[ops[0]] << 3]
        if mn == 'OUT' and ops[0] == '(C)' and ops[1] in R8 and ops[1] != '(HL)':
            return [0xED, 0x41 | R8[ops[1]] << 3]
        if mn == 'IN' and ops[0] == 'A' and ind(ops[1]):
            return [0xDB] + n8(inner(ops[1]))
        if mn == 'OUT' and ops[1] == 'A' and ind(ops[0]):
            return [0xD3] + n8(inner(ops[0]))
        raise AsmError(f'DMC8 alt kumesinde yok / desteklenmiyor: {mn} {",".join(ops)}')

    def parse_lines(self, text):
        out = []
        for no, raw in enumerate(text.splitlines(), 1):
            line = raw.split(';', 1)[0].rstrip()
            if not line.strip():
                continue
            label = None
            m = re.match(r'^([A-Za-z_][A-Za-z0-9_]*):(.*)$', line)
            if m:
                label, line = m.group(1).upper(), m.group(2)
            parts = line.strip().split(None, 1)
            mn = parts[0].upper() if parts else ''
            rest = parts[1] if len(parts) > 1 else ''
            if len(parts) > 1 and rest.split(None, 1)[0].upper() == 'EQU':
                label, mn, rest = mn, 'EQU', rest.split(None, 1)[1]
            out.append((no, raw, label, mn, rest))
        return out

    def assemble(self, text):
        lines = self.parse_lines(text)
        for final in (False, True):
            self._labels_seen = set()
            mem = {}
            pc = 0
            listing = []
            for no, raw, label, mn, rest in lines:
                try:
                    if mn == 'EQU':
                        self.sym[label] = self.val(rest.strip().upper(), final)
                        continue
                    if label:
                        if label in self._labels_seen:
                            raise AsmError(f'etiket tekrar: {label}')
                        self.sym[label] = pc
                        self._labels_seen.add(label)
                    if not mn:
                        continue
                    if mn == 'ORG':
                        pc = self.val(rest.strip().upper(), final)
                        continue
                    if mn in ('DB', 'DW'):
                        data = []
                        for o in split_ops(rest):
                            x = self.val(o, final)
                            data += [x & 0xFF] if mn == 'DB' else [x & 0xFF, x >> 8 & 0xFF]
                    else:
                        data = self.encode(mn, split_ops(rest), final)
                    for i, b in enumerate(data):
                        if pc + i in mem:
                            raise AsmError(f'adres cakismasi {pc + i:04X}h')
                        mem[pc + i] = b
                    listing.append((pc, data, raw))
                    pc += len(data)
                except AsmError as e:
                    raise AsmError(f'satir {no}: {e}\n  {raw}') from None
                except (KeyError, ValueError, IndexError) as e:
                    raise AsmError(f'satir {no}: anlasilamadi ({e})\n  {raw}') from None
        return mem, listing

    _labels_seen = set()


def assemble_file(path):
    a = Assembler()
    mem, listing = a.assemble(open(path, encoding='utf-8').read())
    return mem, listing, a.sym


if __name__ == '__main__':
    mem, listing, sym = assemble_file(sys.argv[1])
    top = max(mem) + 1
    print(f'{sys.argv[1]}: {len(mem)} bayt, son adres {top - 1:04X}h')
