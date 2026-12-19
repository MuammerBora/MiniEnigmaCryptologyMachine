from sim import System
from enigma_ref import crypt
s = System()
s.run(50000)
print('sender pencere', s.s_window())
s.s_type('HAVA')
buf = bytes(s.snd.ram(0xE010, s.snd.ram(0xE006)[0])).decode()
print('sender tampon', buf, 'beklenen', crypt('HAVA','MBD'), 'pencere', s.s_window(), 'PLAIN', s.s_plain(), 'CIPHER', s.s_cipher())
s.press('s_btn', 1, hold=5000, after=400000)   # SEND
print('sender LED %02X' % s.snd.o(6), 'receiver LED %02X' % s.rcv.o(5))
print('receiver duz metin', s.r_plain(), 'ekran', repr(s.r_display()))
