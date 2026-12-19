"""Enigma cekirdegini (tablolar + alt programlar) DMC8 assembly olarak uretir.
Uc programda da ayni cekirdek kullanilir; build.py bunu her dosyaya ekler."""
from enigma_ref import A, R, REF_B

def inv(w):
    return [w.index(A[i]) for i in range(26)]

def fwd(w):
    return [A.index(c) for c in w]

def db(label, vals, comment):
    lines = [f'{label}:' + ' ' * max(1, 8 - len(label)) + f'; {comment}']
    for i in range(0, len(vals), 13):
        lines.append('        DB ' + ','.join(f'{v:02d}' for v in vals[i:i + 13]))
    return '\n'.join(lines)

SEG = [0x77, 0x7C, 0x39, 0x5E, 0x79, 0x71, 0x3D, 0x76, 0x30, 0x1E, 0x75, 0x38, 0x37,
       0x54, 0x3F, 0x73, 0x67, 0x50, 0x6D, 0x78, 0x3E, 0x1C, 0x2A, 0x49, 0x6E, 0x5B,
       0x08, 0x40]

def seg_table():
    out = ['SEG7:   ; 7-segment harf tablosu (bit0=a ... bit6=g, bit7=dp)',
           ';        A   b   C   d   E   F   G   H   I   J   K   L   M',
           '        DB ' + ','.join(f'{v:02X}h' if v > 9 else f'{v:02X}h' for v in SEG[:13]),
           ';        n   O   P   q   r   S   t   U   v   W   X   Y   Z',
           '        DB ' + ','.join(f'{v:02X}h' for v in SEG[13:26]),
           ';        _ (bosluk)   - (gecersiz)',
           '        DB ' + ','.join(f'{v:02X}h' for v in SEG[26:])]
    # 0-ile baslamayan hex: 77h gibi -> Deeds icin rakamla basliyor, sorun yok;
    # 'Fh' gibi harfle baslayanlar icin basa 0 ekle
    fixed = []
    for line in out:
        if line.strip().startswith('DB'):
            head, vals = line.split('DB ')
            vals = ','.join(('0' + v) if v[0] in 'ABCDEF' else v for v in vals.split(','))
            line = head + 'DB ' + vals
        fixed.append(line)
    return '\n'.join(fixed)

CORE_CODE = r"""
;=====================================================================
; ENIGMA CEKIRDEGI (her uc islemcide ayni)
; Rotorlar soldan saga I-II-III, yansitici B, halka ayari AAA.
; Harfler 0..25 olarak tutulur (A=0 ... Z=25).
;=====================================================================

;---------------------------------------------------------------------
; INC26: A = (A+1) mod 26     (sadece A ve bayraklar degisir)
;---------------------------------------------------------------------
INC26:  INC A
        CP 26
        RET C
        XOR A
        RET

;---------------------------------------------------------------------
; STEP: rotorlari bir adim ilerlet (kilometre sayaci + cift adim)
; Orta rotor centikte (E) ise sol ve orta birlikte doner (cift adim).
; Sag rotor centikte (V) ise orta doner. Sag rotor her zaman doner.
; Sadece A ve bayraklar degisir.
;---------------------------------------------------------------------
STEP:   LD A,(POS_M)
        CP NOTCH_M
        JP NZ,STEP_1
        LD A,(POS_L)            ; cift adim: sol rotor
        CALL INC26
        LD (POS_L),A
        LD A,(POS_M)            ; cift adim: orta rotor
        CALL INC26
        LD (POS_M),A
        JP STEP_2
STEP_1: LD A,(POS_R)
        CP NOTCH_R
        JP NZ,STEP_2
        LD A,(POS_M)            ; sag centikte: orta rotor doner
        CALL INC26
        LD (POS_M),A
STEP_2: LD A,(POS_R)            ; sag rotor her basista doner
        CALL INC26
        LD (POS_R),A
        RET

;---------------------------------------------------------------------
; ROTPASS: tek rotor gecisi
; Giris: A = harf, B = rotor konumu, HL = tablo adresi
; Cikis: A = (tablo[(A+B) mod 26] - B) mod 26
; Degisen: A, DE, HL
;---------------------------------------------------------------------
ROTPASS: ADD A,B                ; kontak = harf + konum
        CP 26
        JP C,RP_1
        SUB 26                  ; mod 26
RP_1:   LD E,A
        LD D,0
        ADD HL,DE               ; tablo[kontak]
        LD A,(HL)
        SUB B                   ; konumu geri cikar
        RET NC
        ADD A,26                ; negatifse +26
        RET

;---------------------------------------------------------------------
; ENCRYPT: tek harfi sifrele (Enigma'da sifreleme = cozme)
; Giris: A = harf (0..25), rotor konumlari POS_L/M/R
; Cikis: A = sifreli harf (0..25)
; Degisen: A, B, DE, HL
;---------------------------------------------------------------------
ENCRYPT: LD D,A
        LD A,(POS_R)
        LD B,A
        LD A,D
        LD HL,R3F               ; sag rotor (III) ileri
        CALL ROTPASS
        LD D,A
        LD A,(POS_M)
        LD B,A
        LD A,D
        LD HL,R2F               ; orta rotor (II) ileri
        CALL ROTPASS
        LD D,A
        LD A,(POS_L)
        LD B,A
        LD A,D
        LD HL,R1F               ; sol rotor (I) ileri
        CALL ROTPASS
        LD E,A
        LD D,0
        LD HL,REFB              ; yansitici B
        ADD HL,DE
        LD A,(HL)
        LD D,A
        LD A,(POS_L)
        LD B,A
        LD A,D
        LD HL,R1B               ; sol rotor geri
        CALL ROTPASS
        LD D,A
        LD A,(POS_M)
        LD B,A
        LD A,D
        LD HL,R2B               ; orta rotor geri
        CALL ROTPASS
        LD D,A
        LD A,(POS_R)
        LD B,A
        LD A,D
        LD HL,R3B               ; sag rotor geri
        CALL ROTPASS
        RET

;---------------------------------------------------------------------
; GLYPH: gostergeye yazilacak degeri hazirla
; Gostergeler 2 haneli hex: harf kodu aynen gosterilir
; (A=00 ... Z=19, bosluk=1A). Gecersiz kod -> FF (bos).
; Giris/Cikis: A.  Sadece A degisir.
;---------------------------------------------------------------------
GLYPH:  CP 27
        RET C                   ; 0..26 aynen
        LD A,BLANK              ; gecersiz -> FF
        RET
"""

def core():
    parts = [CORE_CODE.strip('\n'), '',
             ';---------------------------------------------------------------------',
             '; ROTOR TABLOLARI (F = ileri yon, B = geri yon = ters permutasyon)',
             ';---------------------------------------------------------------------',
             db('R1F', fwd(R['I']), 'Rotor I   EKMFLGDQVZNTOWYHXUSPAIBRCJ'),
             db('R1B', inv(R['I']), 'Rotor I   ters'),
             db('R2F', fwd(R['II']), 'Rotor II  AJDKSIRUXBLHWTMCQGZNPYFVOE'),
             db('R2B', inv(R['II']), 'Rotor II  ters'),
             db('R3F', fwd(R['III']), 'Rotor III BDFHJLCPRTXVZNYEIWGAKMUSQO'),
             db('R3B', inv(R['III']), 'Rotor III ters'),
             db('REFB', fwd(REF_B), 'Yansitici B YRUHQSLDPXNGOKMIEBFZCWVJAT')]
    return '\n'.join(parts) + '\n'

if __name__ == '__main__':
    print(core())
