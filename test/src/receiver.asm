; Mini Enigma Link - CPU2 RECEIVER
; Sender'dan mesaji alir, kontrol eder, anahtarla cozup TEXT ekraninda gosterir.
; Anahtar bilinmiyorsa crib'i (WETTER gibi) alip Bombe'ye seri hattan yollar.
; Handshake (alici tarafi), polling, yazilim UART (8N1).

; G/C portlari
P_LINK    EQU 00h      ; IN : bit0-3 veri yarim-bayti, bit4=DAV
P_KEYS    EQU 01h      ; IN : bit0-4 harf anahtarlari
P_BTN     EQU 02h      ; IN : bit0=ENTER bit1=KEY bit2=CRIB bit3=BOMBE bit4=NEXT
P_SRX     EQU 03h      ; IN : bit0 = seri giris (Bombe TX)
P_ACK     EQU 00h      ; OUT: bit0 = ACK (Sender'a)
P_MADR    EQU 01h      ; OUT: LED matris sutun adresi [OB]
P_MTXT    EQU 02h      ; OUT: TEXT matrisi nokta deseni, wC -> Ck [OC]
P_LED     EQU 05h      ; OUT: durum LED'leri
P_STX     EQU 06h      ; OUT: bit0 = seri cikis (Bombe RX)

; LED bitleri
LED_OK    EQU 01h      ; cerceve dogru alindi
LED_CHK   EQU 02h      ; checksum / cerceve hatasi
LED_TOUT  EQU 04h      ; LINK zaman asimi
LED_KEY   EQU 08h      ; anahtar girme modu
LED_CRIB  EQU 10h      ; crib girme modu
LED_BUSY  EQU 20h      ; Bombe calisiyor
LED_BKEY  EQU 40h      ; anahtar Bombe tarafindan bulundu
LED_BNF   EQU 80h      ; Bombe bulamadi / seri hata
LED_RXCLR EQU 07h      ; OK+CHK+TOUT  (Deeds'te ifade kullanmamak icin)
LED_BCLR  EQU 0D8h     ; KEY+CRIB+BKEY+BNF
LED_CBKEY EQU 50h      ; CRIB+BKEY (elle anahtar = yeni arama)
LED_KBKEY EQU 48h      ; KEY+BKEY (yeni crib = yeni arama)

; Sabitler
NOTCH_M   EQU 4
NOTCH_R   EQU 21
MAXLEN    EQU 32
MAXCRIB   EQU 12
SPACE     EQU 26
SPACE1    EQU 27       ; SPACE+1
MAXLEN1   EQU 33       ; MAXLEN+1
LETTER_X  EQU 23
CH_STX    EQU 02h
CH_ETX    EQU 03h
ASCII_A   EQU 41h
BLANK     EQU 0FFh     ; gostergede bos (FF)
ASCII_F   EQU 46h      ; 'F' = bulundu
TIMEOUT   EQU 8000h
BITK      EQU 40       ; UART bit suresi sayaci (Bombe ile AYNI olmali)
HALFK     EQU 20       ; yarim bit
MODE_CRIB EQU 10h

; RAM (8K, E000h-FFFFh)
STACK_TOP EQU 0000h    ; yigin RAM'in en ustunden (FFFFh) asagi buyur
POS_L     EQU 0E000h
POS_M     EQU 0E001h
POS_R     EQU 0E002h
KEY_L     EQU 0E003h
KEY_M     EQU 0E004h
KEY_R     EQU 0E005h
MSG_LEN   EQU 0E006h
MODE      EQU 0E007h    ; 0=normal, 1..3=anahtar, 10h=crib
BTN_OLD   EQU 0E008h
LED_STATE EQU 0E009h
CHK       EQU 0E00Ah
VIEW      EQU 0E00Bh    ; pencerenin ilk harfi
CRIB_LEN  EQU 0E00Ch
EDGES     EQU 0E00Dh
TMP       EQU 0E00Eh
CIPHER    EQU 0E010h    ; alinan sifreli metin (ASCII), 32 bayt
PLAIN     EQU 0E030h    ; cozulmus metin (0..25), 32 bayt
CRIB      EQU 0E050h    ; bilinen kelime (0..25), 12 bayt
REPLY     EQU 0E060h    ; Bombe cevabi, 8 bayt
START_L   EQU 0E068h    ; Bombe'nin aramaya baslayacagi anahtar
START_M   EQU 0E069h
START_R   EQU 0E06Ah
LINE      EQU 0E070h    ; matrise cizilecek 10 hucre
LINE_E    EQU 7Ah       ; LINE+10'un dusuk bayti
SHD_T     EQU 0E080h    ; TEXT matrisinde su an ne var (10)
MBL       EQU 1Fh       ; matriste bos hucre kodu
MBASE     EQU 0E06Bh    ; matris taban adresi (burada hep 0)

        ORG 0000h
        JP START

        ORG 0100h
START:  DI                      ; bu islemcide kesme kullanilmiyor
        LD SP,STACK_TOP
        XOR A
        OUT (P_ACK),A
        LD (LED_STATE),A
        OUT (P_LED),A
        LD (MODE),A
        LD (BTN_OLD),A
        LD (MSG_LEN),A
        LD (CRIB_LEN),A
        LD (VIEW),A
        LD A,1
        OUT (P_STX),A           ; seri hat bosta = 1
        LD A,12                 ; varsayilan anahtar MBD
        LD (KEY_L),A
        LD A,1
        LD (KEY_M),A
        LD A,3
        LD (KEY_R),A
        XOR A
        LD (MBASE),A
        LD C,P_MTXT             ; LED matrisi hazirla
        LD DE,SHD_T
        CALL MAT_INIT

MAIN:   IN A,(P_LINK)           ; DAV=1 ise cerceve basliyor
        BIT 4,A
        CALL NZ,RX_FRAME
        IN A,(P_BTN)            ; tuslari yokla
        LD B,A
        LD A,(BTN_OLD)
        CPL
        AND B
        LD (EDGES),A
        LD A,B
        LD (BTN_OLD),A
        LD A,(EDGES)
        BIT 0,A
        CALL NZ,DO_ENTER
        LD A,(EDGES)
        BIT 1,A
        CALL NZ,DO_KEYMODE
        LD A,(EDGES)
        BIT 2,A
        CALL NZ,DO_CRIBMODE
        LD A,(EDGES)
        BIT 3,A
        CALL NZ,DO_BOMBE
        LD A,(EDGES)
        BIT 4,A
        CALL NZ,DO_NEXT
        CALL REFRESH
        JP MAIN

; Ekran
; REFRESH: moda gore TEXT matrisini (10 harf) ciz
;  normal : PLAIN[VIEW..VIEW+9]   (X -> bosluk)
;  anahtar: [secili_] [ ] [KEY_L] [KEY_M] [KEY_R]
;  crib   : crib harfleri + [secili_]  (alti cizili = imlec)
REFRESH: LD A,(MODE)
        OR A
        JP Z,RF_TEXT
        CP MODE_CRIB
        JP Z,RF_CRIB
        LD HL,LINE              ; --- anahtar modu ---
        IN A,(P_KEYS)
        AND 1Fh
        OR 80h
        LD (HL),A
        INC HL
        LD (HL),MBL
        INC HL
        LD A,(KEY_L)
        LD (HL),A
        INC HL
        LD A,(KEY_M)
        LD (HL),A
        INC HL
        LD A,(KEY_R)
        LD (HL),A
        INC HL
        LD B,5
RK_BL:  LD (HL),MBL
        INC HL
        DEC B
        JP NZ,RK_BL
        JP RF_DRAW

RF_CRIB: LD A,(CRIB_LEN)        ; --- crib modu ---
        LD B,A
        SUB 9
        JP NC,RC_1
        XOR A
RC_1:   LD C,A
        LD (TMP),A
        LD HL,CRIB
        CALL MAKE_LINE
        LD A,(CRIB_LEN)
        CP MAXCRIB
        JP NC,RF_DRAW           ; crib dolu: imlec yok
        LD B,A
        LD A,(TMP)
        LD C,A
        LD A,B
        SUB C                   ; imlec hucresi
        LD E,A
        LD D,0
        LD HL,LINE
        ADD HL,DE
        IN A,(P_KEYS)
        AND 1Fh
        OR 80h
        LD (HL),A
        JP RF_DRAW

RF_TEXT: LD A,(VIEW)            ; --- normal: cozulmus metin ---
        LD C,A
        LD A,(MSG_LEN)
        LD B,A
        LD HL,PLAIN
        CALL MAKE_LINE
        LD HL,LINE              ; X harfi bosluk olarak gosterilir
        LD B,10
RT_X:   LD A,(HL)
        CP LETTER_X
        JP NZ,RT_N
        LD (HL),MBL
RT_N:   INC HL
        DEC B
        JP NZ,RT_X
RF_DRAW: LD DE,SHD_T
        LD C,P_MTXT
        CALL DRAW_DIFF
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

; Tus islemleri
DO_NEXT: LD A,(VIEW)            ; pencereyi 5 harf kaydir
        ADD A,5
        LD B,A
        LD A,(MSG_LEN)
        DEC A
        CP B
        JP NC,DN_1
        LD B,0                  ; sona gelince basa don
DN_1:   LD A,B
        LD (VIEW),A
        RET

DO_KEYMODE: LD A,1
        LD (MODE),A
        LD A,LED_CBKEY
        CALL LED_OFF
        LD A,LED_KEY
        CALL LED_ON
        RET

DO_CRIBMODE: LD A,(MODE)        ; ikinci basis crib modunu kapatir
        CP MODE_CRIB
        JP Z,DC_OFF
        LD A,MODE_CRIB
        LD (MODE),A
        XOR A
        LD (CRIB_LEN),A
        LD A,LED_KBKEY
        CALL LED_OFF
        LD A,LED_CRIB
        CALL LED_ON
        RET
DC_OFF: XOR A
        LD (MODE),A
        LD A,LED_CRIB
        CALL LED_OFF
        RET

DO_ENTER: IN A,(P_KEYS)
        AND 1Fh
        LD C,A
        LD A,(MODE)
        OR A
        RET Z                   ; normal modda ENTER'in isi yok
        CP MODE_CRIB
        JP Z,DE_CRIB
        LD A,C                  ; --- anahtar harfi ---
        CP SPACE
        RET NC
        LD A,(MODE)
        CP 1
        JP NZ,DE_2
        LD A,C
        LD (KEY_L),A
        JP DE_NEXT
DE_2:   CP 2
        JP NZ,DE_3
        LD A,C
        LD (KEY_M),A
        JP DE_NEXT
DE_3:   LD A,C
        LD (KEY_R),A
DE_NEXT: LD A,(MODE)
        INC A
        LD (MODE),A
        CP 4
        RET C
        XOR A                   ; anahtar tamam
        LD (MODE),A
        LD A,LED_KEY
        CALL LED_OFF
        CALL DECRYPT_ALL        ; yeni anahtarla tekrar coz
        RET
DE_CRIB: LD A,C                 ; --- crib harfi ---
        CP SPACE1
        RET NC
        CP SPACE
        JP NZ,DC_1
        LD C,LETTER_X           ; bosluk -> X
DC_1:   LD A,(CRIB_LEN)
        CP MAXCRIB
        RET NC
        LD E,A
        LD D,0
        LD HL,CRIB
        ADD HL,DE
        LD (HL),C
        INC A
        LD (CRIB_LEN),A
        RET

; DECRYPT_ALL: PLAIN = Enigma(CIPHER) , anahtar KEY_L/M/R
DECRYPT_ALL: LD A,(KEY_L)
        LD (POS_L),A
        LD A,(KEY_M)
        LD (POS_M),A
        LD A,(KEY_R)
        LD (POS_R),A
        XOR A
        LD (VIEW),A
        LD A,(MSG_LEN)
        OR A
        RET Z
        LD C,0                  ; C = indeks
DA_LOOP: CALL STEP
        LD HL,CIPHER
        LD E,C
        LD D,0
        ADD HL,DE
        LD A,(HL)
        SUB ASCII_A
        CALL ENCRYPT            ; Enigma: sifreleme = cozme
        LD HL,PLAIN
        LD E,C
        LD D,0
        ADD HL,DE
        LD (HL),A
        INC C
        LD A,(MSG_LEN)
        CP C
        JP NZ,DA_LOOP
        RET

; RX_FRAME: Sender'dan cerceve al (STX LEN harf.. CHK ETX)
RX_FRAME: LD A,LED_RXCLR
        CALL LED_OFF
        CALL GET_BYTE
        JP C,RX_TOUT
        CP CH_STX
        JP NZ,RX_BAD
        CALL GET_BYTE           ; LEN
        JP C,RX_TOUT
        OR A
        JP Z,RX_BAD
        CP MAXLEN1
        JP NC,RX_BAD
        LD (TMP),A
        LD (CHK),A
        LD HL,CIPHER
        LD B,A
RX_LOOP: CALL GET_BYTE
        JP C,RX_TOUT
        LD (HL),A
        LD C,A
        LD A,(CHK)
        ADD A,C
        LD (CHK),A
        INC HL
        DEC B
        JP NZ,RX_LOOP
        CALL GET_BYTE           ; CHK
        JP C,RX_TOUT
        LD C,A
        LD A,(CHK)
        CP C
        JP NZ,RX_BAD
        CALL GET_BYTE           ; ETX
        JP C,RX_TOUT
        CP CH_ETX
        JP NZ,RX_BAD
        LD A,(TMP)              ; cerceve saglam
        LD (MSG_LEN),A
        CALL DECRYPT_ALL
        LD A,LED_BKEY
        CALL LED_OFF
        LD A,LED_OK
        CALL LED_ON
        RET
RX_BAD: LD A,LED_CHK
        CALL LED_ON
        JP RX_FLUSH
RX_TOUT: LD A,LED_TOUT
        CALL LED_ON
RX_FLUSH: XOR A                 ; ACK=0, kalan veriyi bekleme
        OUT (P_ACK),A
        RET

; GET_BYTE: iki yarim-bayt al (once yuksek). Cikis A, CY=1 zaman asimi
; Degisen: A, D, E
GET_BYTE: CALL GET_NIB
        RET C
        RLCA
        RLCA
        RLCA
        RLCA
        LD E,A
        CALL GET_NIB
        RET C
        OR E
        RET

; GET_NIB: alici tarafi 4 adimli el sikisma
;  1) DAV=1 bekle  2) veriyi oku, ACK=1  3) DAV=0 bekle  4) ACK=0
; Cikis: A = yarim-bayt, CY=1 zaman asimi. Degisen: A, D
GET_NIB: PUSH HL
        LD HL,TIMEOUT
GN_W1:  IN A,(P_LINK)
        BIT 4,A
        JP NZ,GN_D1
        DEC HL
        LD A,H
        OR L
        JP NZ,GN_W1
        JP GN_TO
GN_D1:  IN A,(P_LINK)           ; veriyi oku
        AND 0Fh
        LD D,A
        LD A,1
        OUT (P_ACK),A           ; ACK=1
        LD HL,TIMEOUT
GN_W0:  IN A,(P_LINK)
        BIT 4,A
        JP Z,GN_D0
        DEC HL
        LD A,H
        OR L
        JP NZ,GN_W0
        JP GN_TO
GN_D0:  XOR A
        OUT (P_ACK),A           ; ACK=0 (CY=0)
        LD A,D
        POP HL
        RET
GN_TO:  POP HL
        SCF
        RET

; DO_BOMBE: sifreli metni ve crib'i Bombe'ye seri gonder, cevabi bekle
; Giden : STX, CRIB_LEN, crib(ASCII).., MSG_LEN, metin(ASCII)..,
;         SL, SM, SR, CHK, ETX
;         SL, SM, SR = aramanin baslayacagi anahtar (ASCII)
;         Ilk basis: AAA.  Bombe bir anahtar bulduysa (LED_BKEY yanik)
;         ikinci basis "DEVAM" demektir: bulunan anahtar+1'den surer.
;         (Gercek Bombe'deki "stop" -> kontrol -> devam mantigi.)
; Gelen : STX, 'F'/'N', L, M, R (ASCII), POZ, CHK, ETX
; CHK   = STX ile CHK arasindaki baytlarin toplami mod 256
DO_BOMBE: LD A,(MSG_LEN)
        OR A
        RET Z                   ; metin yok
        LD A,(CRIB_LEN)
        OR A
        RET Z                   ; crib yok
        XOR A                   ; baslangic anahtari: AAA
        LD (START_L),A
        LD (START_M),A
        LD (START_R),A
        LD A,(LED_STATE)
        AND LED_BKEY
        JP Z,DB_NEW
        LD A,(KEY_R)            ; DEVAM: KEY + 1 (kilometre sayaci)
        CALL INC26
        LD (START_R),A
        LD A,(KEY_M)
        LD (START_M),A
        LD A,(KEY_L)
        LD (START_L),A
        LD A,(START_R)
        OR A
        JP NZ,DB_NEW
        LD A,(KEY_M)
        CALL INC26
        LD (START_M),A
        OR A
        JP NZ,DB_NEW
        LD A,(KEY_L)
        CALL INC26
        LD (START_L),A
DB_NEW: XOR A
        LD (MODE),A
        LD A,LED_BCLR
        CALL LED_OFF
        LD A,LED_BUSY
        CALL LED_ON
        XOR A
        LD (CHK),A
        LD A,CH_STX
        CALL UTX
        LD A,(CRIB_LEN)
        CALL UTX_CHK
        LD HL,CRIB
        LD A,(CRIB_LEN)
        LD B,A
DB_C:   LD A,(HL)
        ADD A,ASCII_A
        PUSH BC
        CALL UTX_CHK
        POP BC
        INC HL
        DEC B
        JP NZ,DB_C
        LD A,(MSG_LEN)
        CALL UTX_CHK
        LD HL,CIPHER
        LD A,(MSG_LEN)
        LD B,A
DB_M:   LD A,(HL)
        PUSH BC
        CALL UTX_CHK
        POP BC
        INC HL
        DEC B
        JP NZ,DB_M
        LD A,(START_L)
        ADD A,ASCII_A
        CALL UTX_CHK
        LD A,(START_M)
        ADD A,ASCII_A
        CALL UTX_CHK
        LD A,(START_R)
        ADD A,ASCII_A
        CALL UTX_CHK
        LD A,(CHK)
        CALL UTX
        LD A,CH_ETX
        CALL UTX

        ;--- cevabi bekle (NEXT tusu iptal eder) ---
DB_WAIT: CALL URX
        JP C,DB_FAIL
        CP CH_STX
        JP NZ,DB_WAIT           ; STX gelene kadar bekle
        LD HL,REPLY
        LD B,7                  ; 'F' L M R POZ CHK ETX
DB_R:   PUSH BC
        CALL URX
        POP BC
        JP C,DB_FAIL
        LD (HL),A
        INC HL
        DEC B
        JP NZ,DB_R
        LD HL,REPLY             ; CHK = ilk 5 baytin toplami
        LD B,5
        XOR A
DB_S:   ADD A,(HL)
        INC HL
        DEC B
        JP NZ,DB_S
        CP (HL)                 ; HL -> CHK
        JP NZ,DB_FAIL
        INC HL
        LD A,(HL)
        CP CH_ETX
        JP NZ,DB_FAIL
        LD A,(REPLY)
        CP ASCII_F
        JP NZ,DB_FAIL           ; 'N' = bulunamadi
        LD A,(0E061h)            ; REPLY+1 : L
        SUB ASCII_A
        LD (KEY_L),A
        LD A,(0E062h)            ; REPLY+2 : M
        SUB ASCII_A
        LD (KEY_M),A
        LD A,(0E063h)            ; REPLY+3 : R
        SUB ASCII_A
        LD (KEY_R),A
        CALL DECRYPT_ALL
        LD A,(0E064h)            ; REPLY+4 : crib konumu -> pencere oraya
        LD (VIEW),A
        LD A,LED_BUSY
        CALL LED_OFF
        LD A,LED_BKEY
        CALL LED_ON
        RET
DB_FAIL: LD A,LED_BUSY
        CALL LED_OFF
        LD A,LED_BNF
        CALL LED_ON
        RET

; Yazilim UART (8N1, once LSB, bosta hat 1)
; UTX_CHK: A'yi gonder ve CHK'ye ekle. Degisen: A, BC
UTX_CHK: LD B,A
        LD A,(CHK)
        ADD A,B
        LD (CHK),A
        LD A,B
                                ; UTX'e devam eder
; UTX: A'yi seri gonder. Degisen: A, BC
UTX:    LD C,A
        LD B,8
        XOR A
        OUT (P_STX),A           ; baslangic biti (0)
        CALL BITDLY
UT_BIT: LD A,C
        AND 1
        OUT (P_STX),A           ; veri biti
        CALL BITDLY
        SRL C
        DEC B
        JP NZ,UT_BIT
        LD A,1
        OUT (P_STX),A           ; bitis biti (1)
        CALL BITDLY
        RET

; URX: bir bayt al. Baslangic bitini bekler; beklerken NEXT tusu
; iptal eder. Cikis: A = bayt, CY=1 iptal/cerceve hatasi. Degisen: A, BC
URX:    IN A,(P_BTN)            ; iptal? (NEXT)
        BIT 4,A
        JP NZ,UR_ERR
        IN A,(P_SRX)
        BIT 0,A
        JP NZ,URX               ; hat 1 -> bekle
        CALL HALFDLY            ; bitin ortasina git
        IN A,(P_SRX)
        BIT 0,A
        JP NZ,URX               ; parazit, tekrar bekle
        LD B,8
        LD C,0
UR_BIT: CALL BITDLY
        IN A,(P_SRX)
        RRA                     ; bit0 -> CY
        RR C                    ; CY -> C'nin bit7'si (LSB once)
        DEC B
        JP NZ,UR_BIT
        CALL BITDLY
        IN A,(P_SRX)            ; bitis biti 1 olmali
        BIT 0,A
        JP Z,UR_ERR
        LD A,C
        OR A                    ; CY=0
        RET
UR_ERR: SCF
        RET

; BITDLY / HALFDLY: bit ve yarim bit gecikmesi. Degisen: A
BITDLY: LD A,BITK
BD_1:   DEC A
        JP NZ,BD_1
        RET

HALFDLY: LD A,HALFK
HD_1:   DEC A
        JP NZ,HD_1
        RET

;@@CORE@@
;@@MATRIX@@
