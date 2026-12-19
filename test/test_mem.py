# Bellek haritasi kontrolu: ROM 0000h-1FFFh, RAM E000h-FFFFh (Deeds varsayilani)
import sys
sys.argv = ['test2.py']
import runpy
g = runpy.run_path('test2.py')
s = g['s']
for c in (s.snd, s.rcv, s.bmb):
    mid = bytes(c.m.memory[0x2000:0xE000])
    print(c.name, 'ROM/RAM disina yazma yok:', not any(mid), ' SP=%04X' % c.m.sp)
for c in (s.snd, s.rcv, s.bmb):
    print(c.name, 'ROM degismedi:', bytes(c.m.memory[0:0x2000]) == c.rom0)
