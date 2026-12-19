from sim import System
# 1) Receiver yok (ACK hic gelmez) -> LINK ERROR
s = System(); s.run(50000)
s.s_type('AB')
s.run(10)
s.rcv.wiring[0x00] = lambda: 0       # alici hatti dinlemiyor
s.rcv.out[0] = 0
s.snd.wiring[0x02] = lambda: 0              # ACK hatti kopuk
s.press('s_btn', 1, hold=5000, after=3_000_000)
print('1) kopuk hat: sender LED %02X (08=LINK ERROR bekleniyor)' % s.snd.o(6))
# 2) tampon dolu
s = System(); s.run(50000)
s.s_type('A' * 33, gap=8000)
print('2) 33 harf: uzunluk', s.snd.ram(0xE006)[0], 'LED %02X (10=FULL)' % s.snd.o(6))
# 3) crib metinle hic uyusmuyor (her konum elenir) -> 'N'
s = System(); s.run(50000)
s.s_type('AAAA'); s.press('s_btn', 1, hold=5000, after=400000)
ct = s.rcv.ram(0xE010, 4).decode(); print('3) sifreli', ct)
s.press('r_btn', 2); s.r_type(ct); s.press('r_btn', 2)   # crib = sifreli metnin kendisi
s.press('r_btn', 3, hold=5000, after=2_000_000)
print('   konum sayisi', s.bmb.o(4), 'rcv LED %02X (80=bulunamadi)' % s.rcv.o(5), 'bmb LED %02X' % s.bmb.o(5))
# 4) CLEAR + bosluk gosterimi
s = System(); s.run(50000)
s.s_type('AB C'); print('4) uzunluk', s.snd.ram(0xE006)[0], 'pencere', s.s_window())
s.press('s_btn', 3); print('   CLEAR sonrasi uzunluk', s.snd.ram(0xE006)[0], 'pencere', s.s_window())
