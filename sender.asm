; Mini Enigma Link - CPU1 SENDER
; Harfi anahtarlardan alip Enigma ile sifreler, SEND gelince Receiver'a yollar.
; ENTER = kesme, tuslar = polling, Receiver ile DAV/ACK handshake.

; G/C portlari
P_KEYS    EQU 04h      ; IN : bit0-4 harf anahtarlari (0..25, 26=bosluk) [IE]
P_CTRL    EQU 05h      ; IN : bit1=SEND  bit2=KEY  bit3=CLEAR [IF]
P_ACK     EQU 02h      ; IN : bit0=ACK  (Receiver OA bus'i) [IC]
P_MADR    EQU 01h      ; OUT: LED matrislerin sutun adresi (iki matris ortak) [OB]
P_MPLN    EQU 07h      ; OUT: matris nokta deseni (iki matris ortak), wH -> Ck [OH]
P_SEG_L   EQU 02h      ; OUT: hex gosterge, sol rotor penceresi
P_SEG_M   EQU 03h      ; OUT: hex gosterge, orta rotor penceresi
P_SEG_R   EQU 04h      ; OUT: hex gosterge, sag rotor penceresi
P_LINK    EQU 05h      ; OUT: bit0-3 veri yarim-bayti, bit4=DAV
P_LED     EQU 06h      ; OUT: durum LED'leri
P_MCIP    EQU 07h      ; ayni port: CIPHER matrisi adres 64..127 (Address Offset 64)

; LED bitleri
LED_KEY   EQU 01h      ; anahtar girme modu
LED_SEND  EQU 02h      ; gonderiliyor
LED_OK    EQU 04h      ; gonderim basarili
LED_ERR   EQU 08h      ; LINK ERROR (zaman asimi)
LED_FULL  EQU 10h      ; tampon dolu

; Sabitler
NOTCH_M   EQU 4        ; rotor II centigi = E
NOTCH_R   EQU 21       ; rotor III centigi = V
MAXLEN    EQU 32       ; en fazla 32 harf
SPACE     EQU 26       ; bosluk kodu
LETTER_X  EQU 23       ; bosluk -> X (tarihi yontem)
CH_STX    EQU 02h      ; cerceve basi
CH_ETX    EQU 03h      ; cerceve sonu
ASCII_A   EQU 41h
BLANK     EQU 0FFh     ; gostergede bos (FF)
TIMEOUT   EQU 8000h    ; el sikisma zaman asimi sayaci

; RAM (8K, E000h-FFFFh)
STACK_TOP EQU 0000h    ; yigin RAM'in en ustunden (FFFFh) asagi buyur
POS_L     EQU 0E000h    ; anlik rotor konumlari
POS_M     EQU 0E001h
POS_R     EQU 0E002h
KEY_L     EQU 0E003h    ; mesaj anahtari (baslangic konumu)
KEY_M     EQU 0E004h
KEY_R     EQU 0E005h
MSG_LEN   EQU 0E006h
KEY_MODE  EQU 0E007h    ; 0=normal, 1..3 = girilecek rotor
CTRL_OLD  EQU 0E008h    ; tuslarin onceki durumu (kenar algilama)
LED_STATE EQU 0E009h
CHK       EQU 0E00Ah
EDGES     EQU 0E00Bh
TMP_S     EQU 0E00Ch    ; PLAIN penceresinin baslangici
MSG_BUF   EQU 0E010h    ; sifreli mesaj (ASCII), 32 bayt
PLN_BUF   EQU 0E030h    ; duz metin (0..25), 32 bayt  -> PLAIN matrisi
CIP_BUF   EQU 0E050h    ; sifreli metin (0..25), 32 bayt -> CIPHER matrisi
LINE      EQU 0E070h    ; matrise cizilecek 10 hucre
LINE_E    EQU 7Ah       ; LINE+10'un dusuk bayti (dongu sonu)
SHD_P     EQU 0E080h    ; PLAIN matrisinde su an ne var (10)
SHD_C     EQU 0E090h    ; CIPHER matrisinde su an ne var (10)
MBL       EQU 1Fh       ; matriste bos hucre kodu
MBASE     EQU 0E00Dh    ; cizilecek matrisin taban adresi: PLAIN 0, CIPHER 64

        ORG 0000h
        JP START

        ORG 0038h      ; !INT kesme vektoru (ENTER tusu)
        JP ISR

; Ana program
        ORG 0100h
START:  DI
        LD SP,STACK_TOP
        XOR A
        OUT (P_LINK),A          ; DAV=0, veri=0
        LD (LED_STATE),A
        OUT (P_LED),A
        LD (KEY_MODE),A
        LD (CTRL_OLD),A
        LD A,12                 ; varsayilan anahtar MBD
        LD (KEY_L),A
        LD A,1
        LD (KEY_M),A
        LD A,3
        LD (KEY_R),A
        CALL RESET_MSG
        XOR A                   ; iki LED matrisi hazirla
        LD (MBASE),A
        LD C,P_MPLN
        LD DE,SHD_P
        CALL MAT_INIT
        LD A,64
        LD (MBASE),A
        LD C,P_MCIP
        LD DE,SHD_C
        CALL MAT_INIT
        EI                      ; ENTER kesmesine izin ver

MAIN:   CALL SHOW_TEXT          ; matrisleri guncelle (yalniz degisenler)
        IN A,(P_CTRL)           ; tuslari yokla (polling)
        LD B,A
        LD A,(CTRL_OLD)
        CPL
        AND B                   ; yukselen kenar = yeni basis
        LD (EDGES),A
        LD A,B
        LD (CTRL_OLD),A
        LD A,(EDGES)
        BIT 1,A
        CALL NZ,DO_SEND
        LD A,(EDGES)
        BIT 2,A
        CALL NZ,DO_KEYSET
        LD A,(EDGES)
        BIT 3,A
        CALL NZ,DO_CLEAR
        JP MAIN

; RESET_MSG: rotorlari anahtara dondur, tamponu bosalt
RESET_MSG: LD A,(KEY_L)
        LD (POS_L),A
        LD A,(KEY_M)
        LD (POS_M),A
        LD A,(KEY_R)
        LD (POS_R),A
        XOR A
        LD (MSG_LEN),A
        LD A,LED_FULL
        CALL LED_OFF
        CALL SHOW_POS
        RET

; SHOW_POS / SHOW_KEY: rotor penceresini gostergeye yaz
SHOW_POS: LD A,(POS_L)
        CALL GLYPH
        OUT (P_SEG_L),A
        LD A,(POS_M)
        CALL GLYPH
        OUT (P_SEG_M),A
        LD A,(POS_R)
        CALL GLYPH
        OUT (P_SEG_R),A
        RET

SHOW_KEY: LD A,(KEY_L)
        CALL GLYPH
        OUT (P_SEG_L),A
        LD A,(KEY_M)
        CALL GLYPH
        OUT (P_SEG_M),A
        LD A,(KEY_R)
        CALL GLYPH
        OUT (P_SEG_R),A
        RET

; LED_ON / LED_OFF: A = maske.  Degisen: A, B
LED_ON: LD B,A
        LD A,(LED_STATE)
        OR B
        LD (LED_STATE),A
        OUT (P_LED),A
        RET

LED_OFF: CPL
        LD B,A
        LD A,(LED_STATE)
        AND B
        LD (LED_STATE),A
        OUT (P_LED),A
        RET

; DO_KEYSET: anahtar girme modunu ac (sonraki 3 ENTER = L, M, R)
DO_KEYSET: DI
        LD A,1
        LD (KEY_MODE),A
        LD A,LED_KEY
        CALL LED_ON
        CALL SHOW_KEY
        EI
        RET

; DO_CLEAR: mesaji sil, hata LED'lerini sondur
DO_CLEAR: DI
        CALL RESET_MSG
        LD A,LED_OK
        CALL LED_OFF
        LD A,LED_ERR
        CALL LED_OFF
        EI
        RET

; Kesme servis programi (ENTER)
; Anahtar modunda harfi anahtara yazar; normal modda harfi sifreler.
ISR:    PUSH AF
        PUSH BC
        PUSH DE
        PUSH HL
        IN A,(P_KEYS)
        AND 1Fh
        CP 27                   ; 27..31 gecersiz kod
        JP NC,ISR_END
        LD C,A                  ; C = girilen kod
        LD A,(KEY_MODE)
        OR A
        JP Z,ISR_LET

        ;--- anahtar modu ---
        LD A,C
        CP SPACE                ; anahtarda bosluk olmaz
        JP NC,ISR_END
        LD A,(KEY_MODE)
        CP 1
        JP NZ,IK_2
        LD A,C
        LD (KEY_L),A
        JP IK_NEXT
IK_2:   CP 2
        JP NZ,IK_3
        LD A,C
        LD (KEY_M),A
        JP IK_NEXT
IK_3:   LD A,C
        LD (KEY_R),A
IK_NEXT: CALL SHOW_KEY
        LD A,(KEY_MODE)
        INC A
        LD (KEY_MODE),A
        CP 4
        JP C,ISR_END
        XOR A                   ; 3 harf tamam -> normal mod
        LD (KEY_MODE),A
        LD A,LED_KEY
        CALL LED_OFF
        CALL RESET_MSG          ; yeni anahtarla bastan basla
        JP ISR_END

        ;--- normal mod: harfi sifrele ---
ISR_LET: LD A,(MSG_LEN)
        CP MAXLEN
        JP C,IL_1
        LD A,LED_FULL           ; tampon dolu
        CALL LED_ON
        JP ISR_END
IL_1:   LD A,C
        CP SPACE
        JP NZ,IL_2
        LD C,LETTER_X           ; bosluk -> X
IL_2:   LD A,(MSG_LEN)          ; PLN_BUF[MSG_LEN] = duz harf
        LD E,A
        LD D,0
        LD HL,PLN_BUF
        ADD HL,DE
        LD (HL),C
        CALL STEP               ; once rotor doner (gercek Enigma gibi)
        LD A,C
        CALL ENCRYPT
        LD C,A                  ; C = sifreli harf (0..25)
        LD A,(MSG_LEN)          ; MSG_BUF[MSG_LEN] = ASCII
        LD E,A
        LD D,0
        LD HL,MSG_BUF
        ADD HL,DE
        LD A,C
        ADD A,ASCII_A
        LD (HL),A
        LD HL,CIP_BUF           ; CIP_BUF[MSG_LEN] = sifreli harf
        ADD HL,DE
        LD (HL),C
        LD A,(MSG_LEN)
        INC A
        LD (MSG_LEN),A
        CALL SHOW_POS

ISR_END: POP HL
        POP DE
        POP BC
        POP AF
        EI                      ; DMC8'de RETI yok: EI + RET
        RET

; SHOW_TEXT: PLAIN matrisi = son 9 harf + secili harf (alti cizili imlec)
;            CIPHER matrisi = son 10 sifreli harf
SHOW_TEXT: LD A,(MSG_LEN)
        LD B,A
        SUB 9
        JP NC,ST_1
        XOR A                   ; 9'dan kisa: bastan goster
ST_1:   LD (TMP_S),A
        LD C,A
        LD HL,PLN_BUF
        CALL MAKE_LINE
        LD A,(MSG_LEN)
        CP MAXLEN
        JP NC,ST_2              ; tampon dolu: imlec yok
        LD B,A
        LD A,(TMP_S)
        LD C,A
        LD A,B
        SUB C                   ; imlec hucresi = uzunluk - baslangic
        LD E,A
        LD D,0
        LD HL,LINE
        ADD HL,DE
        IN A,(P_KEYS)           ; anahtarlarda secili harf (canli)
        AND 1Fh
        OR 80h                  ; alt cizgi
        LD (HL),A
ST_2:   XOR A
        LD (MBASE),A            ; PLAIN matrisi: adres 0..63
        LD DE,SHD_P
        LD C,P_MPLN
        CALL DRAW_DIFF
        LD A,(MSG_LEN)
        LD B,A
        SUB 10
        JP NC,ST_3
        XOR A
ST_3:   LD C,A
        LD HL,CIP_BUF
        CALL MAKE_LINE
        LD A,64
        LD (MBASE),A            ; CIPHER matrisi: adres 64..127
        LD DE,SHD_C
        LD C,P_MCIP
        CALL DRAW_DIFF
        RET

; DO_SEND: cerceveyi gonder
; Cerceve: STX, LEN, harf[LEN], CHK, ETX
; CHK = (LEN + harflerin toplami) mod 256
DO_SEND: DI                     ; gonderim sirasinda kesme yok
        LD A,(MSG_LEN)
        OR A
        JP Z,DS_END             ; bos mesaj gonderilmez
        LD A,LED_OK
        CALL LED_OFF
        LD A,LED_ERR
        CALL LED_OFF
        LD A,LED_SEND
        CALL LED_ON
        LD A,CH_STX
        CALL SEND_BYTE
        JP C,DS_ERR
        LD A,(MSG_LEN)
        LD (CHK),A
        CALL SEND_BYTE
        JP C,DS_ERR
        LD HL,MSG_BUF
        LD A,(MSG_LEN)
        LD B,A
DS_LOOP: LD A,(HL)
        LD C,A
        LD A,(CHK)
        ADD A,C
        LD (CHK),A
        LD A,C
        PUSH HL
        PUSH BC
        CALL SEND_BYTE
        POP BC                  ; POP bayraklari bozmaz
        POP HL
        JP C,DS_ERR
        INC HL
        DEC B
        JP NZ,DS_LOOP
        LD A,(CHK)
        CALL SEND_BYTE
        JP C,DS_ERR
        LD A,CH_ETX
        CALL SEND_BYTE
        JP C,DS_ERR
        LD A,LED_OK             ; basarili
        CALL LED_ON
        CALL RESET_MSG          ; yeni mesaj ayni anahtarla baslar
        JP DS_END
DS_ERR: XOR A
        OUT (P_LINK),A          ; hatti birak
        LD A,LED_ERR            ; LINK ERROR
        CALL LED_ON
DS_END: LD A,LED_SEND
        CALL LED_OFF
        EI
        RET

; SEND_BYTE: A'yi iki yarim-bayt olarak gonder (once yuksek)
; Cikis: CY=1 zaman asimi.  Degisen: A, BC, DE, HL
SEND_BYTE: PUSH AF
        RRCA
        RRCA
        RRCA
        RRCA
        AND 0Fh
        CALL SEND_NIB
        JP C,SB_ERR
        POP AF
        AND 0Fh
        CALL SEND_NIB
        RET
SB_ERR: POP BC                  ; yigini duzelt (CY korunur)
        RET

; SEND_NIB: 4 adimli el sikisma
;  1) veri yaz, sonra DAV=1   2) ACK=1 bekle
;  3) DAV=0                   4) ACK=0 bekle
; Giris: A = yarim-bayt. Cikis: CY=1 zaman asimi. Degisen: A, D, HL
SEND_NIB: LD D,A
        OUT (P_LINK),A          ; once veri (DAV=0) -> hat oturur
        OR 10h
        OUT (P_LINK),A          ; sonra DAV=1
        LD HL,TIMEOUT
SN_W1:  IN A,(P_ACK)            ; ACK=1 bekle
        BIT 0,A
        JP NZ,SN_A1
        DEC HL
        LD A,H
        OR L
        JP NZ,SN_W1
        SCF                     ; zaman asimi
        RET
SN_A1:  LD A,D
        OUT (P_LINK),A          ; DAV=0
        LD HL,TIMEOUT
SN_W0:  IN A,(P_ACK)            ; ACK=0 bekle
        BIT 0,A
        JP Z,SN_OK
        DEC HL
        LD A,H
        OR L
        JP NZ,SN_W0
        SCF
        RET
SN_OK:  OR A                    ; CY=0
        RET

; Enigma cekirdegi (uc islemcide de ayni)
; Rotorlar soldan saga I-II-III, yansitici B, halka ayari AAA.
; Harfler 0..25 olarak tutulur (A=0 ... Z=25).

; INC26: A = (A+1) mod 26     (sadece A ve bayraklar degisir)
INC26:  INC A
        CP 26
        RET C
        XOR A
        RET

; STEP: rotorlari bir adim ilerlet (kilometre sayaci + cift adim)
; Orta rotor centikte (E) ise sol ve orta birlikte doner (cift adim).
; Sag rotor centikte (V) ise orta doner. Sag rotor her zaman doner.
; Sadece A ve bayraklar degisir.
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

; ROTPASS: tek rotor gecisi
; Giris: A = harf, B = rotor konumu, HL = tablo adresi
; Cikis: A = (tablo[(A+B) mod 26] - B) mod 26
; Degisen: A, DE, HL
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

; ENCRYPT: tek harfi sifrele (Enigma'da sifreleme = cozme)
; Giris: A = harf (0..25), rotor konumlari POS_L/M/R
; Cikis: A = sifreli harf (0..25)
; Degisen: A, B, DE, HL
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

; GLYPH: gostergeye yazilacak degeri hazirla
; Gostergeler 2 haneli hex: harf kodu aynen gosterilir
; (A=00 ... Z=19, bosluk=1A). Gecersiz kod -> FF (bos).
; Giris/Cikis: A.  Sadece A degisir.
GLYPH:  CP 27
        RET C                   ; 0..26 aynen
        LD A,BLANK              ; gecersiz -> FF
        RET

; Rotor tablolari (F ileri, B geri yon)
R1F:     ; Rotor I   EKMFLGDQVZNTOWYHXUSPAIBRCJ
        DB 04,10,12,05,11,06,03,16,21,25,13,19,14
        DB 22,24,07,23,20,18,15,00,08,01,17,02,09
R1B:     ; Rotor I   ters
        DB 20,22,24,06,00,03,05,15,21,25,01,04,02
        DB 10,12,19,07,23,18,11,17,08,13,16,14,09
R2F:     ; Rotor II  AJDKSIRUXBLHWTMCQGZNPYFVOE
        DB 00,09,03,10,18,08,17,20,23,01,11,07,22
        DB 19,12,02,16,06,25,13,15,24,05,21,14,04
R2B:     ; Rotor II  ters
        DB 00,09,15,02,25,22,17,11,05,01,03,10,14
        DB 19,24,20,16,06,04,13,07,23,12,08,21,18
R3F:     ; Rotor III BDFHJLCPRTXVZNYEIWGAKMUSQO
        DB 01,03,05,07,09,11,02,15,17,19,23,21,25
        DB 13,24,04,08,22,06,00,10,12,20,18,16,14
R3B:     ; Rotor III ters
        DB 19,00,06,01,15,02,18,03,16,04,20,05,21
        DB 13,25,07,24,08,23,09,22,11,17,10,14,12
REFB:    ; Yansitici B YRUHQSLDPXNGOKMIEBFZCWVJAT
        DB 24,17,20,07,16,18,11,03,15,23,13,06,14
        DB 10,12,08,04,01,05,25,02,22,21,09,00,19
; LED matris (64x8): 10 harf, her harf 6 sutun
; (5 sutun harf + 1 sutun bosluk). Sutun adresi P_MADR portuna,
; nokta deseni veri portuna (C) yazilir. Veri portunun yazma darbesi
; (w) matrisin Ck girisine bagli: her OUT bir sutunu matrise yazar.
; Kod: 0..25 = A..Z, diger = bos.  bit7 = alt cizgi (imlec).
; MBASE: matrisin taban adresi. Iki matris ayni adres/veri hattini
; paylasabilir; ikinci matrisin Deeds'teki 'Address Offset' ayari 64.
; DRAW_CELL: A = kod, B = hucre (0..9), C = veri portu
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

; MAKE_LINE: LINE[0..9] = kaynak[C..C+9], uzunlugu asan hucre bos
; Giris: HL = kaynak (kodlar), C = baslangic, B = uzunluk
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

; DRAW_DIFF: LINE'i matrise ciz; yalniz degisen hucreler cizilir
; Giris: DE = golge tampon (ekranda ne var), C = veri portu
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

; MAT_INIT: son 4 sutunu sil, golgeyi gecersiz yap (ilk cizim tam olur)
; Giris: C = veri portu, DE = golge tampon, (MBASE) = taban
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

; FONT: 5x7 harfler, her harf 5 sutun bayti (bit0 = ust nokta)
FONT:   DB 7Ch,12h,11h,12h,7Ch   ; A
        DB 7Fh,49h,49h,49h,36h   ; B
        DB 3Eh,41h,41h,41h,22h   ; C
        DB 7Fh,41h,41h,22h,1Ch   ; D
        DB 7Fh,49h,49h,49h,41h   ; E
        DB 7Fh,09h,09h,09h,01h   ; F
        DB 3Eh,41h,49h,49h,7Ah   ; G
        DB 7Fh,08h,08h,08h,7Fh   ; H
        DB 00h,41h,7Fh,41h,00h   ; I
        DB 20h,40h,41h,3Fh,01h   ; J
        DB 7Fh,08h,14h,22h,41h   ; K
        DB 7Fh,40h,40h,40h,40h   ; L
        DB 7Fh,02h,0Ch,02h,7Fh   ; M
        DB 7Fh,04h,08h,10h,7Fh   ; N
        DB 3Eh,41h,41h,41h,3Eh   ; O
        DB 7Fh,09h,09h,09h,06h   ; P
        DB 3Eh,41h,51h,21h,5Eh   ; Q
        DB 7Fh,09h,19h,29h,46h   ; R
        DB 46h,49h,49h,49h,31h   ; S
        DB 01h,01h,7Fh,01h,01h   ; T
        DB 3Fh,40h,40h,40h,3Fh   ; U
        DB 1Fh,20h,40h,20h,1Fh   ; V
        DB 3Fh,40h,38h,40h,3Fh   ; W
        DB 63h,14h,08h,14h,63h   ; X
        DB 07h,08h,70h,08h,07h   ; Y
        DB 61h,51h,49h,45h,43h   ; Z
FONT_BL: DB 00h,00h,00h,00h,00h   ; bos
