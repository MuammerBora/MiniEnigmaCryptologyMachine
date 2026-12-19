"""3 adet DMC8'i (Z80 uyumlu cekirdek, z80 paketi) ayni anda calistiran
test duzenegi. Portlar Deeds-DcS'deki kablolama ile birebir baglanir."""
import os
import z80
from dmc8asm import Assembler
from matrix_gen import FONT
COL2CH = {tuple(v): k for k, v in FONT.items()}

ASM = os.path.join(os.path.dirname(__file__), '..', 'asm')
GLYPH2CH = {i: chr(65 + i) for i in range(26)}
GLYPH2CH.update({0xFF: ' ', 26: '_'})


class CPU:
    def __init__(self, name, wiring):
        self.name = name
        a = Assembler()
        mem, _ = a.assemble(open(os.path.join(ASM, name + '.asm')).read())
        self.sym = a.sym
        self.m = z80.Z80Machine()
        img = bytearray(0x10000)
        for k, v in mem.items():
            img[k] = v
        self.m.set_memory_block(0, bytes(img))
        self.rom0 = bytes(img[:0x2000])   # ROM'a yazma kontrolu icin
        self.out = {}
        self.wiring = wiring          # port -> fonksiyon (giris)
        self.m.set_input_callback(lambda addr: self.wiring.get(addr & 0xFF, lambda: 0xFF)() & 0xFF)
        self.m.set_output_callback(self._out)
        self.m.set_get_int_vector_callback(lambda: 0xFF)   # RST 38h
        self.int_pending = False
        self.ticks = 0
        self.stop_hook = None
        self.madr = None          # LED matris adres portu
        self.mats = {}            # veri portu -> 64 sutun

    def _out(self, addr, val):
        self.out[addr & 0xFF] = val
        p = addr & 0xFF
        if p in self.mats:        # veri portunun yazma darbesi -> sutun yazilir
            a = self.out.get(self.madr, 0)
            for off, m in self.mats[p]:          # her matris kendi adres araliginda
                if off <= a < off + 64:
                    m[a - off] = val
        if self.stop_hook and self.stop_hook(addr & 0xFF, val):
            self.m.ticks_to_stop = 1          # tek-CPU kosusunu hemen durdur

    def o(self, port):
        return self.out.get(port, 0)

    def run(self, t):
        self.m.ticks_to_stop = t
        self.m.run()
        self.ticks += t - self.m.ticks_to_stop
        if self.int_pending and self.m.iff1:
            if self.m.on_handle_active_int():
                self.int_pending = False   # !INTA istegi siler

    def mtext(self, port):
        """Matristeki 10 hucreyi harfe cevir ('_' = imlec, '?' = bilinmeyen)."""
        m = port; r = ''
        for c in range(10):
            cols = m[6*c:6*c+5]
            ch = ' ' if not any(x & 0x7F for x in cols) else COL2CH.get(tuple(x & 0x7F for x in cols), '?')
            r += ch.lower() if any(x & 0x80 for x in cols) else ch
        return r

    def ram(self, addr, n=1):
        return bytes(self.m.memory[addr:addr + n])


class System:
    def __init__(self):
        self.sw = {'s_keys': 0, 's_btn': 0, 'r_keys': 0, 'r_btn': 0, 'b_sw': 0}
        S = self
        self.snd = CPU('sender', {
            0x04: lambda: S.sw['s_keys'],
            0x05: lambda: S.sw['s_btn'],
            0x02: lambda: S.rcv.out.get(0x00, 0)})
        self.rcv = CPU('receiver', {
            0x00: lambda: S.snd.o(0x05),
            0x01: lambda: S.sw['r_keys'],
            0x02: lambda: S.sw['r_btn'],
            0x03: lambda: S.bmb.out.get(0x00, 1) & 1})
        self.bmb = CPU('bombe', {
            0x00: lambda: S.rcv.out.get(0x06, 1) & 1,
            0x01: lambda: S.sw['b_sw']})
        self.t = 0
        self.s_pm, self.s_cm, self.r_tm = [0]*64, [0]*64, [0]*64
        self.snd.madr = 0x01; self.snd.mats = {0x07: [(0, self.s_pm), (64, self.s_cm)]}
        self.rcv.madr = 0x01; self.rcv.mats = {0x02: [(0, self.r_tm)]}

    def run(self, t, slice_=40, cpus=None):
        cpus = cpus or (self.snd, self.rcv, self.bmb)
        end = self.t + t
        while self.t < end:
            for c in cpus:
                c.run(slice_)
            self.t += slice_

    # --- kullanici eylemleri ---
    def s_type(self, text, gap=20000):
        for ch in text:
            self.sw['s_keys'] = 26 if ch == ' ' else ord(ch) - 65
            self.run(3000)
            self.snd.int_pending = True     # ENTER -> !INT
            self.run(gap)

    def press(self, which, bit, hold=8000, after=8000):
        self.sw[which] |= 1 << bit
        self.run(hold)
        self.sw[which] &= ~(1 << bit)
        self.run(after)

    def r_type(self, text):
        for ch in text:
            self.sw['r_keys'] = 26 if ch == ' ' else ord(ch) - 65
            self.run(4000)
            self.press('r_btn', 0)

    def r_display(self):
        return self.rcv.mtext(self.r_tm)

    def s_plain(self):
        return self.snd.mtext(self.s_pm)

    def s_cipher(self):
        return self.snd.mtext(self.s_cm)

    def r_plain(self):
        n = self.rcv.ram(0xE006)[0]
        return ''.join(chr(65 + x) for x in self.rcv.ram(0xE030, n))

    def s_window(self):
        return ''.join(GLYPH2CH.get(self.snd.o(p), '?') for p in (2, 3, 4))
