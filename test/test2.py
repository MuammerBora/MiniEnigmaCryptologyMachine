import sys
from sim import System
from enigma_ref import crypt
key, msg, crib, lk = (sys.argv[1:5] + ['QEV', 'BUGUN HAVA ACIK GUNESLI', 'HAVA', '1'][len(sys.argv)-1:])[:4]
s = System(); s.run(50000)
s.press('s_btn', 2); s.s_type(key)
s.s_type(msg)
buf = s.snd.ram(0xE010, s.snd.ram(0xE006)[0]).decode()
print('anahtar', key, 'sifreli', buf, 'OK' if buf == crypt(msg.replace(' ', 'X'), key) else 'HATA')
s.press('s_btn', 1, hold=5000, after=600000)
print('LED snd %02X rcv %02X | yanlis anahtarla: %s' % (s.snd.o(6), s.rcv.o(5), s.r_plain()))
s.press('r_btn', 2); s.r_type(crib); s.press('r_btn', 2)
s.bmb.stop_hook = lambda port, v: s.solo and port == 5 and not (v & 2)
s.solo = False
s.sw['b_sw'] = (0x20 | (ord(key[0]) - 65)) if lk == '1' else 0
for stop in range(1, 6):
    t0 = s.bmb.ticks
    s.press('r_btn', 3, hold=5000, after=5000)
    while not (s.rcv.o(5) & 0xC0):
        if s.bmb.o(5) & 0x02:
            s.solo = True
            s.run(100000, slice_=100000, cpus=[s.bmb])   # arama: sadece Bombe
            s.solo = False
        else:
            s.run(20000, slice_=20)
    s.run(200000)
    k = ''.join(chr(65+x) for x in s.rcv.ram(0xE003, 3))
    print(f'stop {stop}: LED rcv {s.rcv.o(5):02X} konum sayisi {s.bmb.o(4)} anahtar {k} '
          f'sure {s.bmb.ticks - t0:,} T  cozum {s.r_plain()}  ekran {s.r_display()!r}')
    if not (s.rcv.o(5) & 0x40) or s.r_plain()[1:] == msg.replace(' ', 'X')[1:]:
        break
