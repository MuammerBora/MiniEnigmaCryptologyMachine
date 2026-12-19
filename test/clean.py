# Yorum susu temizligi: ;==== / ;---- cizgilerini kaldirir, baslik satirlarini sadelestirir
import re
DECO = re.compile(r'^\s*;\s*[=\-]{6,}\s*$')
TITLED = re.compile(r'^\s*;[\s=\-]*[=\-]{4,}\s*(.+?)\s*[=\-]{4,}\s*$')

def head(t):
    t = t.strip()
    letters = [c for c in t if c.isalpha()]
    if letters and all(c.isupper() for c in letters):
        w = t.split(' ')
        for i, x in enumerate(w):
            keep = len(x) <= 3 or '/' in x or any(ch.isdigit() for ch in x)
            if i == 0 and not keep:
                w[i] = x[0] + x[1:].lower()
            elif not keep:
                w[i] = x.lower()
        t = ' '.join(w)
    return '; ' + t

def clean(src):
    out = []
    for line in src.split('\n'):
        s = line.rstrip('\r')
        if DECO.match(s):
            continue
        m = TITLED.match(s)
        if m:
            out.append(head(m.group(1)))
            continue
        out.append(s)
    # ard arda bos satirlari teke indir
    res = []
    for s in out:
        if s.strip() == '' and res and res[-1].strip() == '':
            continue
        res.append(s)
    # tek basina BUYUK baslik yorumlarini sadelestir (onu bos satir ya da kod izliyorsa)
    for i, s in enumerate(res):
        st = s.strip()
        if st.startswith(';') and not s.startswith(' ') and len(st) > 3:
            body = st[1:].strip()
            letters = [c for c in body if c.isalpha()]
            if len(letters) > 4 and all(c.isupper() for c in letters) and (i == 0 or res[i-1].strip() == ''):
                res[i] = head(body)
    return '\n'.join(res)

FIX = {
    '; ANA program': '; Ana program',
    '; ANA DONGU: cerceve al -> ele -> tara -> cevap ver': '; Ana dongu: cerceve al, konumlari ele, tara, cevap ver',
    '; ENIGMA CEKIRDEGI (her uc islemcide ayni)': '; Enigma cekirdegi (uc islemcide de ayni)',
    '; KESME SERVIS PROGRAMI (ENTER tusu)': '; Kesme servis programi (ENTER)',
    '; LED MATRIS (64x8 nokta): 10 harf hucresi, hucre = 6 sutun': '; LED matris (64x8): 10 harf, her harf 6 sutun',
    '; ROTOR TABLOLARI (F = ileri yon, B = geri yon = ters permutasyon)': '; Rotor tablolari (F ileri, B geri yon)',
    '; YAZILIM UART (8N1, LSB once, bosta hat = 1)': '; Yazilim UART (8N1, once LSB, bosta hat 1)',
    '; ANA DONGU: cerceve al -> ele -> tara -> cevap ver': '; Ana dongu: cerceve al, konumlari ele, tara, cevap ver',
    '; TUS islemleri': '; Tus islemleri',
    '; YAZILIM UART (8N1, LSB once, bosta hat = 1) - Receiver ile ayni': '; Yazilim UART (Receiver ile ayni)',
}
_clean = clean
def clean(src):
    out = _clean(src).split('\n')
    return '\n'.join(FIX.get(l.rstrip('\r'), l) for l in out)
