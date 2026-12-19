; Mini Enigma Link - CPU3 MINI-BOMBE
; Sifreli metin + crib gelir, anahtari bilmeden bulur.
; 1) Konum eleme: Enigma harfi kendine sifrelemez, crib o konuma oturamaz.
; 2) Tarama: her aday anahtarla coz, gecerli konumda crib cikiyor mu bak.
;    LEFT ROTOR bit5=1 -> sol rotor belli, 676 aday. bit5=0 -> 17576 aday.
; 3) Sonuc seri hattan geri: 'F' L M R konum, bulamazsa 'N'.

; G/C portlari
P_SRX     EQU 00h      ; IN : bit0 = seri giris (Receiver TX)
P_SW      EQU 01h      ; IN : bit0-4 bilinen sol rotor, bit5 = sol biliniyor
P_STX     EQU 00h      ; OUT: bit0 = seri cikis (Receiver RX)
P_SEG_L   EQU 01h      ; OUT: hex gosterge aday anahtar L
P_SEG_M   EQU 02h      ; OUT: hex gosterge aday anahtar M
P_SEG_R   EQU 03h      ; OUT: hex gosterge aday anahtar R
P_CNT     EQU 04h      ; OUT: gecerli crib konumu sayisi (2 hex gosterge)
P_LED     EQU 05h      ; OUT: durum LED'leri

; LED bitleri
LED_RX    EQU 01h      ; veri aliniyor
LED_RUN   EQU 02h      ; arama suruyor
LED_FOUND EQU 04h      ; anahtar bulundu
LED_NF    EQU 08h      ; bulunamadi
LED_ERR   EQU 10h      ; seri / cerceve hatasi
LED_CLRALL EQU 1Fh     ; tum LED'ler

; Sabitler
NOTCH_M   EQU 4
NOTCH_R   EQU 21
MAXLEN    EQU 32
MAXLEN1   EQU 33
MAXCRIB1  EQU 13       ; MAXCRIB+1
CH_STX    EQU 02h
CH_ETX    EQU 03h
ASCII_A   EQU 41h
BLANK     EQU 0FFh     ; gostergede bos (FF)
ASCII_F   EQU 46h
ASCII_N   EQU 4Eh
BITK      EQU 40       ; UART bit suresi (Receiver ile AYNI)
HALFK     EQU 20

; RAM (8K, E000h-FFFFh)
STACK_TOP EQU 0000h    ; yigin RAM'in en ustunden (FFFFh) asagi buyur
POS_L     EQU 0E000h    ; Enigma cekirdeginin kullandigi konumlar
POS_M     EQU 0E001h
POS_R     EQU 0E002h
CAND_L    EQU 0E003h    ; denenen baslangic anahtari
CAND_M    EQU 0E004h
CAND_R    EQU 0E005h
CRIB_LEN  EQU 0E006h
MSG_LEN   EQU 0E007h
NVALID    EQU 0E008h    ; gecerli konum sayisi
LIMIT     EQU 0E009h    ; cozulecek harf sayisi (son gecerli konum + crib)
CHK       EQU 0E00Ah
FOUNDPOS  EQU 0E00Bh
LED_STATE EQU 0E00Ch
LKNOWN    EQU 0E00Dh    ; 1 = sol rotor biliniyor
LASTP     EQU 0E00Eh    ; son konum = MSG_LEN - CRIB_LEN
IDX       EQU 0E00Fh
CRIB      EQU 0E020h    ; crib (0..25), 16 bayt
CIPH      EQU 0E030h    ; sifreli metin (0..25), 32 bayt
VALID     EQU 0E050h    ; konum gecerli mi (1/0), 32 bayt
DECR      EQU 0E070h    ; aday anahtarla cozulmus metin, 32 bayt

        ORG 0000h
        JP START

        ORG 0100h
START:  DI
        LD SP,STACK_TOP
        LD A,1
        OUT (P_STX),A           ; seri hat bosta = 1
        XOR A
        LD (LED_STATE),A
        OUT (P_LED),A
        OUT (P_CNT),A
        CALL BLANK3

; Ana dongu: cerceve al, konumlari ele, tara, cevap ver
MAIN:   CALL RX_FRAME
        JP C,MAIN               ; hatali cerceve, tekrar bekle
        CALL FILTER
        LD A,(NVALID)
        OUT (P_CNT),A
        OR A
        JP Z,NOTFOUND           ; hic gecerli konum yok
        CALL SEARCH
        JP C,FOUND
NOTFOUND: LD A,LED_RUN
        CALL LED_OFF
        LD A,LED_NF
        CALL LED_ON
        XOR A
        LD (CAND_L),A
        LD (CAND_M),A
        LD (CAND_R),A
        LD (FOUNDPOS),A
        LD A,ASCII_N
        CALL REPLY
        JP MAIN
FOUND:  LD A,LED_RUN
        CALL LED_OFF
        LD A,LED_FOUND
        CALL LED_ON
        CALL SHOW_CAND
        LD A,ASCII_F
        CALL REPLY
        JP MAIN

; RX_FRAME: STX, CRIB_LEN, crib.., MSG_LEN, metin.., SL, SM, SR, CHK, ETX
; (SL SM SR = aramanin baslayacagi anahtar; "devam" icin kullanilir)
; Cikis: CY=1 hata.  Harfler 0..25'e cevrilerek saklanir.
RX_FRAME: CALL URX              ; STX bekle
        JP C,RX_FRAME
        CP CH_STX
        JP NZ,RX_FRAME
        LD A,LED_CLRALL
        CALL LED_OFF
        LD A,LED_RX
        CALL LED_ON
        XOR A
        LD (CHK),A
        CALL URX_CHK            ; CRIB_LEN
        JP C,RF_ERR
        OR A
        JP Z,RF_ERR
        CP MAXCRIB1
        JP NC,RF_ERR
        LD (CRIB_LEN),A
        LD HL,CRIB
        LD B,A
        CALL RX_LETTERS
        JP C,RF_ERR
        CALL URX_CHK            ; MSG_LEN
        JP C,RF_ERR
        OR A
        JP Z,RF_ERR
        CP MAXLEN1
        JP NC,RF_ERR
        LD (MSG_LEN),A
        LD HL,CIPH
        LD B,A
        CALL RX_LETTERS
        JP C,RF_ERR
        LD HL,CAND_L            ; baslangic anahtari (L, M, R)
        LD B,3
        CALL RX_LETTERS
        JP C,RF_ERR
        CALL URX                ; CHK
        JP C,RF_ERR
        LD B,A
        LD A,(CHK)
        CP B
        JP NZ,RF_ERR
        CALL URX                ; ETX
        JP C,RF_ERR
        CP CH_ETX
        JP NZ,RF_ERR
        LD A,LED_RX
        CALL LED_OFF
        OR A                    ; CY=0
        RET
RF_ERR: LD A,LED_RX
        CALL LED_OFF
        LD A,LED_ERR
        CALL LED_ON
        SCF
        RET

; RX_LETTERS: B adet harf al, HL'den itibaren 0..25 olarak yaz
RX_LETTERS: PUSH BC
        CALL URX_CHK
        POP BC
        RET C
        SUB ASCII_A
        CP 26
        JP NC,RL_ERR            ; A..Z disi
        LD (HL),A
        INC HL
        DEC B
        JP NZ,RX_LETTERS
        OR A
        RET
RL_ERR: SCF
        RET

; URX_CHK: URX + CHK'ye ekle
URX_CHK: CALL URX
        RET C
        LD B,A
        LD A,(CHK)
        ADD A,B
        LD (CHK),A
        LD A,B
        OR A                    ; CY=0
        RET

; FILTER: konum eleme (Enigma harfi kendine sifrelemez)
; p = 0..MSG_LEN-CRIB_LEN icin: her i'de CIPH[p+i] <> CRIB[i] ise gecerli
FILTER: XOR A
        LD (NVALID),A
        LD (LIMIT),A
        LD HL,VALID             ; VALID[] temizle
        LD B,MAXLEN
FL_CLR: LD (HL),A
        INC HL
        DEC B
        JP NZ,FL_CLR
        LD A,(CRIB_LEN)
        LD B,A
        LD A,(MSG_LEN)
        SUB B
        RET C                   ; metin crib'den kisa
        LD (LASTP),A
        XOR A
        LD (IDX),A              ; IDX = p
FL_P:   LD A,(IDX)
        LD E,A
        LD D,0
        LD HL,CIPH
        ADD HL,DE               ; HL -> CIPH[p]
        LD DE,CRIB              ; DE -> CRIB[0]
        LD A,(CRIB_LEN)
        LD B,A
FL_I:   LD A,(DE)
        CP (HL)
        JP Z,FL_NEXT            ; ayni harf -> imkansiz konum
        INC HL
        INC DE
        DEC B
        JP NZ,FL_I
        LD A,(IDX)              ; gecerli konum
        LD E,A
        LD D,0
        LD HL,VALID
        ADD HL,DE
        LD (HL),1
        LD A,(NVALID)
        INC A
        LD (NVALID),A
        LD A,(CRIB_LEN)         ; LIMIT = p + CRIB_LEN
        LD B,A
        LD A,(IDX)
        ADD A,B
        LD (LIMIT),A
FL_NEXT: LD A,(LASTP)
        LD B,A
        LD A,(IDX)
        CP B
        RET Z                   ; son konum islendi
        INC A
        LD (IDX),A
        JP FL_P

; SEARCH: aday anahtarlari CAND_L/M/R'den baslayarak sirayla dene
; Cikis: CY=1 bulundu (CAND_L/M/R, FOUNDPOS), CY=0 bulunamadi
SEARCH: LD A,LED_RUN
        CALL LED_ON
        XOR A
        LD (LKNOWN),A
        IN A,(P_SW)
        BIT 5,A
        JP Z,SR_LOOP            ; sol rotor bilinmiyor -> tam tarama
        AND 1Fh
        CP 26
        JP NC,SR_LOOP           ; gecersiz harf -> tam tarama
        LD B,A
        LD A,1
        LD (LKNOWN),A
        LD A,(CAND_L)
        CP B
        JP Z,SR_LOOP            ; devam: sol rotor zaten dogru
        LD A,B                  ; yeni arama: L = bilinen, M = R = A
        LD (CAND_L),A
        XOR A
        LD (CAND_M),A
        LD (CAND_R),A
SR_LOOP: LD A,(CAND_R)          ; her 26 adayda bir ekrani guncelle
        OR A
        CALL Z,SHOW_CAND
        CALL TEST_KEY
        RET C                   ; bulundu
        LD A,(CAND_R)           ; sonraki aday (kilometre sayaci)
        CALL INC26
        LD (CAND_R),A
        OR A
        JP NZ,SR_LOOP
        LD A,(CAND_M)
        CALL INC26
        LD (CAND_M),A
        OR A
        JP NZ,SR_LOOP
        LD A,(LKNOWN)
        OR A
        RET NZ                  ; sol biliniyordu, aday bitti (CY=0)
        LD A,(CAND_L)
        CALL INC26
        LD (CAND_L),A
        OR A
        JP NZ,SR_LOOP
        RET                     ; 17576 aday bitti (CY=0)

; TEST_KEY: CAND anahtariyla ilk LIMIT harfi coz, gecerli konumlarda
; crib'i ara.  Cikis: CY=1 bulundu (FOUNDPOS)
TEST_KEY: LD A,(CAND_L)
        LD (POS_L),A
        LD A,(CAND_M)
        LD (POS_M),A
        LD A,(CAND_R)
        LD (POS_R),A
        LD C,0                  ; C = harf indeksi
TK_DEC: CALL STEP
        LD HL,CIPH
        LD E,C
        LD D,0
        ADD HL,DE
        LD A,(HL)
        CALL ENCRYPT
        LD HL,DECR
        LD E,C
        LD D,0
        ADD HL,DE
        LD (HL),A
        INC C
        LD A,(LIMIT)
        CP C
        JP NZ,TK_DEC
        ; --- gecerli konumlarda crib karsilastir ---
        LD C,0                  ; C = p
TK_P:   LD HL,VALID
        LD E,C
        LD D,0
        ADD HL,DE
        LD A,(HL)
        OR A
        JP Z,TK_NEXT
        LD HL,DECR
        ADD HL,DE               ; HL -> DECR[p]
        LD DE,CRIB
        LD A,(CRIB_LEN)
        LD B,A
TK_I:   LD A,(DE)
        CP (HL)
        JP NZ,TK_NEXT           ; uyusmadi, sonraki konum
        INC HL
        INC DE
        DEC B
        JP NZ,TK_I
        LD A,C                  ; tum crib uyustu!
        LD (FOUNDPOS),A
        SCF
        RET
TK_NEXT: LD A,(LASTP)
        CP C
        JP Z,TK_NO
        INC C
        JP TK_P
TK_NO:  OR A                    ; CY=0
        RET

; REPLY: A = 'F' ya da 'N'.  Gonderilen: STX, A, L, M, R, POZ, CHK, ETX
REPLY:  LD D,A                  ; D = durum (UTX D'yi bozmaz)
        LD A,CH_STX
        CALL UTX
        XOR A
        LD (CHK),A
        LD A,D
        CALL UTX_CHK
        LD A,(CAND_L)
        ADD A,ASCII_A
        CALL UTX_CHK
        LD A,(CAND_M)
        ADD A,ASCII_A
        CALL UTX_CHK
        LD A,(CAND_R)
        ADD A,ASCII_A
        CALL UTX_CHK
        LD A,(FOUNDPOS)
        CALL UTX_CHK
        LD A,(CHK)
        CALL UTX
        LD A,CH_ETX
        CALL UTX
        RET

; SHOW_CAND / BLANK3: aday anahtar gostergesi
SHOW_CAND: LD A,(CAND_L)
        CALL GLYPH
        OUT (P_SEG_L),A
        LD A,(CAND_M)
        CALL GLYPH
        OUT (P_SEG_M),A
        LD A,(CAND_R)
        CALL GLYPH
        OUT (P_SEG_R),A
        RET

BLANK3: LD A,BLANK
        OUT (P_SEG_L),A
        OUT (P_SEG_M),A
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

; Yazilim UART (Receiver ile ayni)
UTX_CHK: LD B,A
        LD A,(CHK)
        ADD A,B
        LD (CHK),A
        LD A,B

UTX:    LD C,A
        LD B,8
        XOR A
        OUT (P_STX),A           ; baslangic biti
        CALL BITDLY
UT_BIT: LD A,C
        AND 1
        OUT (P_STX),A           ; veri biti
        CALL BITDLY
        SRL C
        DEC B
        JP NZ,UT_BIT
        LD A,1
        OUT (P_STX),A           ; bitis biti
        CALL BITDLY
        RET

URX:    IN A,(P_SRX)
        BIT 0,A
        JP NZ,URX               ; baslangic bitini bekle
        CALL HALFDLY
        IN A,(P_SRX)
        BIT 0,A
        JP NZ,URX
        LD B,8
        LD C,0
UR_BIT: CALL BITDLY
        IN A,(P_SRX)
        RRA
        RR C
        DEC B
        JP NZ,UR_BIT
        CALL BITDLY
        IN A,(P_SRX)
        BIT 0,A
        JP Z,UR_ERR             ; bitis biti 0 -> cerceve hatasi
        LD A,C
        OR A
        RET
UR_ERR: SCF
        RET

BITDLY: LD A,BITK
BD_1:   DEC A
        JP NZ,BD_1
        RET

HALFDLY: LD A,HALFK
HD_1:   DEC A
        JP NZ,HD_1
        RET

;@@CORE@@
