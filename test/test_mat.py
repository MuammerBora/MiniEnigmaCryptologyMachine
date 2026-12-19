from sim import System
from enigma_ref import crypt
s = System(); s.run(50000)
print('bos     PLAIN[%s] CIPHER[%s] RCV[%s]' % (s.s_plain(), s.s_cipher(), s.r_display()))
s.sw['s_keys'] = 22; s.run(30000)
print('W secili PLAIN[%s]' % s.s_plain())
msg = 'WETTERHEUTEKLAR'
for i, ch in enumerate(msg):
    s.s_type(ch)
    if i in (0, 5, 14): print(f'{i+1:2d} harf PLAIN[{s.s_plain()}] CIPHER[{s.s_cipher()}]')
print('beklenen sifre', crypt(msg, 'MBD'))
s.press('s_btn', 1, hold=5000, after=600000)
print('RCV[%s] LED %02X' % (s.r_display(), s.rcv.o(5)))
s.press('r_btn', 4); print('NEXT RCV[%s]' % s.r_display())
s.press('r_btn', 4); print('NEXT RCV[%s]' % s.r_display())
s.press('r_btn', 4); print('NEXT RCV[%s]' % s.r_display())
s.press('r_btn', 2); s.sw['r_keys']=22; s.run(40000); print('CRIB  RCV[%s]' % s.r_display())
s.r_type('WETTER'); s.sw['r_keys']=0; s.run(40000); print('WETTER RCV[%s]' % s.r_display())
s.press('r_btn', 2); print('crib kapali RCV[%s]' % s.r_display())
s.press('r_btn', 1); s.sw['r_keys']=16; s.run(40000); print('KEY  RCV[%s]' % s.r_display())
