;=====================================================================
; MINI-ENIGMA LINK  -  CPU 1 : SENDER (Sifreleyici)
; DMC8 / Deeds-DcS
;
; Gorev : Anahtarlardan harf al, Enigma ile sifrele, mesaji tampona
;         yaz, SEND ile Receiver'a 4-bit paralel + DAV/ACK el sikismali
;         (handshake) cerceve olarak gonder.
; Teknik: KESME (ENTER tusu -> !INT -> 0038h), POLLING (kontrol
;         tuslari), CIFT YONLU HANDSHAKE (DAV/ACK + zaman asimi).
;=====================================================================

;------------------------- G/C PORTLARI ------------------------------
P_KEYS    EQU 04h      ; IN : bit0-4 harf anahtarlari (0..25, 26=bosluk) [IE]
P_CTRL    EQU 05h      ; IN : bit1=SEND  bit2=KEY  bit3=CLEAR [IF]
P_ACK     EQU 02h      ; IN : bit0=ACK  (Receiver OA bus'i) [IC]
P_SEG_IN  EQU 00h      ; OUT: hex gosterge, secili harf (canli)
P_SEG_CIP EQU 01h      ; OUT: hex gosterge, son sifreli harf
P_SEG_L   EQU 02h      ; OUT: hex gosterge, sol rotor penceresi
P_SEG_M   EQU 03h      ; OUT: hex gosterge, orta rotor penceresi
P_SEG_R   EQU 04h      ; OUT: hex gosterge, sag rotor penceresi
P_LINK    EQU 05h      ; OUT: bit0-3 veri yarim-bayti, bit4=DAV
P_LED     EQU 06h      ; OUT: durum LED'leri
P_LEN     EQU 07h      ; OUT: mesaj uzunlugu (2 hex gosterge)

;------------------------- LED BITLERI -------------------------------
LED_KEY   EQU 01h      ; anahtar girme modu
LED_SEND  EQU 02h      ; gonderiliyor
LED_OK    EQU 04h      ; gonderim basarili
LED_ERR   EQU 08h      ; LINK ERROR (zaman asimi)
LED_FULL  EQU 10h      ; tampon dolu

;------------------------- SABITLER ----------------------------------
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

;------------------------- RAM (8K, E000h-FFFFh) ---------------------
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
MSG_BUF   EQU 0E010h    ; sifreli mesaj (ASCII), 32 bayt

;=====================================================================
        ORG 0000h
        JP START

        ORG 0038h      ; !INT kesme vektoru (ENTER tusu)
        JP ISR

;=====================================================================
; ANA PROGRAM
;=====================================================================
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
        EI                      ; ENTER kesmesine izin ver

MAIN:   IN A,(P_KEYS)           ; secili harfi canli goster
        AND 1Fh
        CALL GLYPH
        OUT (P_SEG_IN),A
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

;---------------------------------------------------------------------
; RESET_MSG: rotorlari anahtara dondur, tamponu bosalt
;---------------------------------------------------------------------
RESET_MSG: LD A,(KEY_L)
        LD (POS_L),A
        LD A,(KEY_M)
        LD (POS_M),A
        LD A,(KEY_R)
        LD (POS_R),A
        XOR A
        LD (MSG_LEN),A
        OUT (P_LEN),A
        LD A,BLANK
        OUT (P_SEG_CIP),A       ; sifre gostergesi bos
        LD A,LED_FULL
        CALL LED_OFF
        CALL SHOW_POS
        RET

;---------------------------------------------------------------------
; SHOW_POS / SHOW_KEY: rotor penceresini gostergeye yaz
;---------------------------------------------------------------------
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

;---------------------------------------------------------------------
; LED_ON / LED_OFF: A = maske.  Degisen: A, B
;---------------------------------------------------------------------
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

;---------------------------------------------------------------------
; DO_KEYSET: anahtar girme modunu ac (sonraki 3 ENTER = L, M, R)
;---------------------------------------------------------------------
DO_KEYSET: DI
        LD A,1
        LD (KEY_MODE),A
        LD A,LED_KEY
        CALL LED_ON
        CALL SHOW_KEY
        EI
        RET

;---------------------------------------------------------------------
; DO_CLEAR: mesaji sil, hata LED'lerini sondur
;---------------------------------------------------------------------
DO_CLEAR: DI
        CALL RESET_MSG
        LD A,LED_OK
        CALL LED_OFF
        LD A,LED_ERR
        CALL LED_OFF
        EI
        RET

;=====================================================================
; KESME SERVIS PROGRAMI (ENTER tusu)
; Anahtar modunda harfi anahtara yazar; normal modda harfi sifreler.
;=====================================================================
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
IL_2:   CALL STEP               ; once rotor doner (gercek Enigma gibi)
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
        LD A,(MSG_LEN)
        INC A
        LD (MSG_LEN),A
        OUT (P_LEN),A
        LD A,C
        CALL GLYPH
        OUT (P_SEG_CIP),A
        CALL SHOW_POS

ISR_END: POP HL
        POP DE
        POP BC
        POP AF
        EI                      ; DMC8'de RETI yok: EI + RET
        RET

;=====================================================================
; DO_SEND: cerceveyi gonder
; Cerceve: STX, LEN, harf[LEN], CHK, ETX
; CHK = (LEN + harflerin toplami) mod 256
;=====================================================================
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

;---------------------------------------------------------------------
; SEND_BYTE: A'yi iki yarim-bayt olarak gonder (once yuksek)
; Cikis: CY=1 zaman asimi.  Degisen: A, BC, DE, HL
;---------------------------------------------------------------------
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

;---------------------------------------------------------------------
; SEND_NIB: 4 adimli el sikisma
;  1) veri yaz, sonra DAV=1   2) ACK=1 bekle
;  3) DAV=0                   4) ACK=0 bekle
; Giris: A = yarim-bayt. Cikis: CY=1 zaman asimi. Degisen: A, D, HL
;---------------------------------------------------------------------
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

;---------------------------------------------------------------------
; ROTOR TABLOLARI (F = ileri yon, B = geri yon = ters permutasyon)
;---------------------------------------------------------------------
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
