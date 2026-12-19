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

;@@CORE@@
;@@MATRIX@@
