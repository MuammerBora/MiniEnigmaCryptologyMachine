;=====================================================================
; MINI-ENIGMA LINK  -  CPU 2 : RECEIVER (Alici / Dinleme istasyonu)
; DMC8 / Deeds-DcS
;
; Gorev : Sender'dan DAV/ACK el sikismasiyla cerceve al, dogrula,
;         anahtarla coz, 4 haneli hex pencerede goster.
;         Anahtar bilinmiyorsa: bilinen kelimeyi (crib, or. HAVA) gir,
;         BOMBE tusuyla sifreli metni + crib'i asenkron seri hatla
;         Bombe islemcisine gonder, bulunan anahtari geri al ve coz.
; Teknik: CIFT YONLU HANDSHAKE (alici tarafi), POLLING,
;         ASENKRON SERI (yazilim UART, 8N1, LSB once).
;=====================================================================

;------------------------- G/C PORTLARI ------------------------------
P_LINK    EQU 00h      ; IN : bit0-3 veri yarim-bayti, bit4=DAV
P_KEYS    EQU 01h      ; IN : bit0-4 harf anahtarlari
P_BTN     EQU 02h      ; IN : bit0=ENTER bit1=KEY bit2=CRIB bit3=BOMBE bit4=NEXT
P_SRX     EQU 03h      ; IN : bit0 = seri giris (Bombe TX)
P_ACK     EQU 00h      ; OUT: bit0 = ACK (Sender'a)
P_D0      EQU 01h      ; OUT: hex gosterge hane 0 (en sol)   P_D0..P_D3 ardisik
P_LED     EQU 05h      ; OUT: durum LED'leri
P_STX     EQU 06h      ; OUT: bit0 = seri cikis (Bombe RX)

;------------------------- LED BITLERI -------------------------------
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

;------------------------- SABITLER ----------------------------------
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

;------------------------- RAM (8K, E000h-FFFFh) ---------------------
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

;=====================================================================
        ORG 0000h
        JP START

;=====================================================================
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

;=====================================================================
; EKRAN
;=====================================================================
;---------------------------------------------------------------------
; REFRESH: moda gore 4 haneli pencereyi ciz
;  normal : PLAIN[VIEW..VIEW+3] (X -> bosluk)
;  anahtar: [secili] [KEY_L] [KEY_M] [KEY_R]
;  crib   : [secili] [son 3 crib harfi]
;---------------------------------------------------------------------
REFRESH: LD A,(MODE)
        OR A
        JP Z,RF_TEXT
        CP MODE_CRIB
        JP Z,RF_CRIB
        IN A,(P_KEYS)           ; anahtar modu
        AND 1Fh
        CALL GLYPH
        OUT (P_D0),A
        LD A,(KEY_L)
        CALL GLYPH
        OUT (02h),A
        LD A,(KEY_M)
        CALL GLYPH
        OUT (03h),A
        LD A,(KEY_R)
        CALL GLYPH
        OUT (04h),A
        RET

RF_CRIB: IN A,(P_KEYS)
        AND 1Fh
        CALL GLYPH
        OUT (P_D0),A
        LD C,02h                ; hane 1..3 = crib'in son 3 harfi
        LD A,(CRIB_LEN)
        SUB 3                   ; baslangic = CRIB_LEN-3 (negatifse bos)
        LD B,A
RC_LOOP: LD A,B
        CP MAXCRIB              ; negatif (>=F0h) ya da sinir disi -> bos
        JP NC,RC_BLANK
        LD A,(CRIB_LEN)
        DEC A
        CP B
        JP C,RC_BLANK
        LD HL,CRIB
        LD E,B
        LD D,0
        ADD HL,DE
        LD A,(HL)
        CALL GLYPH
        JP RC_OUT
RC_BLANK: LD A,BLANK
RC_OUT: OUT (C),A
        INC B
        INC C
        LD A,C
        CP 05h
        JP NZ,RC_LOOP
        RET

RF_TEXT: LD C,P_D0
        LD A,(VIEW)
        LD B,A
RT_LOOP: LD A,(MSG_LEN)
        DEC A
        CP B                    ; B > MSG_LEN-1 ise bos
        JP C,RT_BLANK
        LD A,(MSG_LEN)
        OR A
        JP Z,RT_BLANK
        LD HL,PLAIN
        LD E,B
        LD D,0
        ADD HL,DE
        LD A,(HL)
        CP LETTER_X             ; X bosluk olarak gosterilir
        JP Z,RT_BLANK
        CALL GLYPH
        JP RT_OUT
RT_BLANK: LD A,BLANK
RT_OUT: OUT (C),A
        INC B
        INC C
        LD A,C
        CP 05h
        JP NZ,RT_LOOP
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

;=====================================================================
; TUS ISLEMLERI
;=====================================================================
DO_NEXT: LD A,(VIEW)            ; pencereyi bir harf kaydir
        INC A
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

;=====================================================================
; DECRYPT_ALL: PLAIN = Enigma(CIPHER) , anahtar KEY_L/M/R
;=====================================================================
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

;=====================================================================
; RX_FRAME: Sender'dan cerceve al (STX LEN harf.. CHK ETX)
;=====================================================================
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

;---------------------------------------------------------------------
; GET_BYTE: iki yarim-bayt al (once yuksek). Cikis A, CY=1 zaman asimi
; Degisen: A, D, E
;---------------------------------------------------------------------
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

;---------------------------------------------------------------------
; GET_NIB: alici tarafi 4 adimli el sikisma
;  1) DAV=1 bekle  2) veriyi oku, ACK=1  3) DAV=0 bekle  4) ACK=0
; Cikis: A = yarim-bayt, CY=1 zaman asimi. Degisen: A, D
;---------------------------------------------------------------------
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

;=====================================================================
; DO_BOMBE: sifreli metni ve crib'i Bombe'ye seri gonder, cevabi bekle
; Giden : STX, CRIB_LEN, crib(ASCII).., MSG_LEN, metin(ASCII)..,
;         SL, SM, SR, CHK, ETX
;         SL, SM, SR = aramanin baslayacagi anahtar (ASCII)
;         Ilk basis: AAA.  Bombe bir anahtar bulduysa (LED_BKEY yanik)
;         ikinci basis "DEVAM" demektir: bulunan anahtar+1'den surer.
;         (Gercek Bombe'deki "stop" -> kontrol -> devam mantigi.)
; Gelen : STX, 'F'/'N', L, M, R (ASCII), POZ, CHK, ETX
; CHK   = STX ile CHK arasindaki baytlarin toplami mod 256
;=====================================================================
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

;=====================================================================
; YAZILIM UART (8N1, LSB once, bosta hat = 1)
;=====================================================================
;---------------------------------------------------------------------
; UTX_CHK: A'yi gonder ve CHK'ye ekle. Degisen: A, BC
;---------------------------------------------------------------------
UTX_CHK: LD B,A
        LD A,(CHK)
        ADD A,B
        LD (CHK),A
        LD A,B
                                ; UTX'e devam eder
;---------------------------------------------------------------------
; UTX: A'yi seri gonder. Degisen: A, BC
;---------------------------------------------------------------------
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

;---------------------------------------------------------------------
; URX: bir bayt al. Baslangic bitini bekler; beklerken NEXT tusu
; iptal eder. Cikis: A = bayt, CY=1 iptal/cerceve hatasi. Degisen: A, BC
;---------------------------------------------------------------------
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

;---------------------------------------------------------------------
; BITDLY / HALFDLY: bit ve yarim bit gecikmesi. Degisen: A
;---------------------------------------------------------------------
BITDLY: LD A,BITK
BD_1:   DEC A
        JP NZ,BD_1
        RET

HALFDLY: LD A,HALFK
HD_1:   DEC A
        JP NZ,HD_1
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
