"""LED matris modulu (64x8) ve 5x7 harf yazi tipi -> assembly metni."""
FONT = {
 'A':[0x7C,0x12,0x11,0x12,0x7C],'B':[0x7F,0x49,0x49,0x49,0x36],'C':[0x3E,0x41,0x41,0x41,0x22],
 'D':[0x7F,0x41,0x41,0x22,0x1C],'E':[0x7F,0x49,0x49,0x49,0x41],'F':[0x7F,0x09,0x09,0x09,0x01],
 'G':[0x3E,0x41,0x49,0x49,0x7A],'H':[0x7F,0x08,0x08,0x08,0x7F],'I':[0x00,0x41,0x7F,0x41,0x00],
 'J':[0x20,0x40,0x41,0x3F,0x01],'K':[0x7F,0x08,0x14,0x22,0x41],'L':[0x7F,0x40,0x40,0x40,0x40],
 'M':[0x7F,0x02,0x0C,0x02,0x7F],'N':[0x7F,0x04,0x08,0x10,0x7F],'O':[0x3E,0x41,0x41,0x41,0x3E],
 'P':[0x7F,0x09,0x09,0x09,0x06],'Q':[0x3E,0x41,0x51,0x21,0x5E],'R':[0x7F,0x09,0x19,0x29,0x46],
 'S':[0x46,0x49,0x49,0x49,0x31],'T':[0x01,0x01,0x7F,0x01,0x01],'U':[0x3F,0x40,0x40,0x40,0x3F],
 'V':[0x1F,0x20,0x40,0x20,0x1F],'W':[0x3F,0x40,0x38,0x40,0x3F],'X':[0x63,0x14,0x08,0x14,0x63],
 'Y':[0x07,0x08,0x70,0x08,0x07],'Z':[0x61,0x51,0x49,0x45,0x43]}

CODE = r"""
;=====================================================================
; LED MATRIS (64x8 nokta): 10 harf hucresi, hucre = 6 sutun
; (5 sutun harf + 1 sutun bosluk). Sutun adresi P_MADR portuna,
; nokta deseni veri portuna (C) yazilir. Veri portunun yazma darbesi
; (w) matrisin Ck girisine bagli: her OUT bir sutunu matrise yazar.
; Kod: 0..25 = A..Z, diger = bos.  bit7 = alt cizgi (imlec).
; MBASE: matrisin taban adresi. Iki matris ayni adres/veri hattini
; paylasabilir; ikinci matrisin Deeds'teki 'Address Offset' ayari 64.
;=====================================================================
;---------------------------------------------------------------------
; DRAW_CELL: A = kod, B = hucre (0..9), C = veri portu
;---------------------------------------------------------------------
DRAW_CELL: PUSH AF
        PUSH BC
        PUSH DE
        PUSH HL
        LD D,A
        AND 80h
        LD E,A                  ; E = alt cizgi deseni
        LD A,B
        ADD A,A
        LD B,A
        ADD A,A
        ADD A,B                 ; A = 6*hucre
        LD B,A
        LD A,(MBASE)            ; + matrisin taban adresi (0 / 64)
        ADD A,B
        LD B,A                  ; B = ilk sutun adresi
        LD A,D
        AND 7Fh
        CP 26
        JP C,DW_LET
        LD HL,FONT_BL           ; harf degil -> bos
        JP DW_GO
DW_LET: LD D,A
        ADD A,A
        ADD A,A
        ADD A,D                 ; A = 5*kod
        LD HL,FONT
        ADD A,L                 ; HL = FONT + 5*kod
        LD L,A
        LD A,H
        ADC A,0
        LD H,A
DW_GO:  LD D,5                  ; 5 sutun
DW_LP:  LD A,B
        OUT (P_MADR),A          ; once adres
        LD A,(HL)
        OR E
        OUT (C),A               ; sonra desen -> matrise yazilir
        INC HL
        INC B
        DEC D
        JP NZ,DW_LP
        LD A,B                  ; 6. sutun: harf arasi bosluk
        OUT (P_MADR),A
        XOR A
        OUT (C),A
        POP HL
        POP DE
        POP BC
        POP AF
        RET

;---------------------------------------------------------------------
; MAKE_LINE: LINE[0..9] = kaynak[C..C+9], uzunlugu asan hucre bos
; Giris: HL = kaynak (kodlar), C = baslangic, B = uzunluk
;---------------------------------------------------------------------
MAKE_LINE: LD E,C
        LD D,0
        ADD HL,DE
        LD DE,LINE
ML_LP:  LD A,C
        CP B
        JP NC,ML_BL
        LD A,(HL)
        JP ML_ST
ML_BL:  LD A,MBL
ML_ST:  LD (DE),A
        INC HL
        INC DE
        INC C
        LD A,E
        CP LINE_E
        JP NZ,ML_LP
        RET

;---------------------------------------------------------------------
; DRAW_DIFF: LINE'i matrise ciz; yalniz degisen hucreler cizilir
; Giris: DE = golge tampon (ekranda ne var), C = veri portu
;---------------------------------------------------------------------
DRAW_DIFF: LD HL,LINE
        LD B,0
DD_LP:  LD A,(DE)
        CP (HL)
        JP Z,DD_NX              ; ayni -> cizme
        LD A,(HL)
        LD (DE),A
        CALL DRAW_CELL
DD_NX:  INC HL
        INC DE
        INC B
        LD A,B
        CP 10
        JP NZ,DD_LP
        RET

;---------------------------------------------------------------------
; MAT_INIT: son 4 sutunu sil, golgeyi gecersiz yap (ilk cizim tam olur)
; Giris: C = veri portu, DE = golge tampon, (MBASE) = taban
;---------------------------------------------------------------------
MAT_INIT: LD A,(MBASE)
        ADD A,60
        LD B,A                  ; B = taban + 60
        PUSH DE                 ; D sayac olacak, DE'yi sakla
        LD D,4
MI_LP:  LD A,B
        OUT (P_MADR),A
        XOR A
        OUT (C),A
        INC B
        DEC D
        JP NZ,MI_LP
        POP DE                  ; golge adresi geri
        LD B,10
        LD A,0FEh
MI_SH:  LD (DE),A
        INC DE
        DEC B
        JP NZ,MI_SH
        RET
"""

def matrix():
    lines = [CODE.strip('\n'), '',
             ';---------------------------------------------------------------------',
             '; FONT: 5x7 harfler, her harf 5 sutun bayti (bit0 = ust nokta)',
             ';---------------------------------------------------------------------']
    first = True
    for ch in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ':
        vals = ','.join(f'{v:02X}h' if v >= 0xA0 or f'{v:02X}'[0].isalpha() else f'{v:02X}h' for v in FONT[ch])
        vals = ','.join(('0' + f'{v:02X}h') if f'{v:02X}'[0].isalpha() else f'{v:02X}h' for v in FONT[ch])
        lab = 'FONT:   ' if first else '        '
        lines.append(f'{lab}DB {vals}   ; {ch}')
        first = False
    lines.append('FONT_BL: DB 00h,00h,00h,00h,00h   ; bos')
    return '\n'.join(lines) + '\n'

if __name__ == '__main__':
    print(matrix())
