# Deeds-DcS Bağlantı Rehberi (MiniEnigmaLink.pbs)

Devre üç tane **DMC8 Enhanced Microcomputer** bileşeninden oluşur (Custom Components → "DMC8 Enhanced Microcomputer"; düz "DMC8 Microcomputer" Basic sürümdür, .mc8 dosyası ona yüklenmez). Her bileşene ilgili `.mc8` proje dosyası yüklenir.

Portlar 8 bitlik **bus** pinleridir: anahtarlar (Input Dip-Switches, bus version), göstergeler (Two Digit Hex Display, bus version), LED matris ekranlar (Displays → Dot-matrix Displays → 64 x 8 pixels), LED dizileri ve işlemciler arası bağlantılar **Bus** modu (Ctrl+B) ile çizilir. Tek pinler (Reset, Int, flip-flop) **Wire** modu (Ctrl+W) ile çizilir.

## Genel kurallar

- **Bellek / sistem (McE proje ayarı, .mc8 başlığı):** Enhanced (SYS 2), 10 MHz, ROM 8K 0000h–1FFFh, RAM 8K **E000h–FFFFh**. Yığın RAM'in en üstünden aşağı büyür (`STACK_TOP EQU 0000h`).
- **Metin ekranları:** LED Matrix Display 8×64. Pinler: **A** (sütun adresi), **D** (sütunun 8 noktası, D0 = üst), **Ck** (yükselen kenarda yazar), **W** (yazma izni, '1'e bağlı). Ck, ilgili çıkış portunun **wX** (yazma darbesi) ucuna bağlıdır: işlemci `OUT` yapınca ekran o sütunu yazar. Her harf 5 sütun + 1 boşluk = 6 sütun, ekranda 10 harf.
- **Hex göstergeler:** rotor/aday göstergeleri harf kodunu gösterir: A=00 … Z=19 (25), **FF = boş**.
- **Dip anahtarlar:** **en üstteki anahtar = bit 0**.
- **Reset:** her işlemcinin Reset pinine bir **Reset Generator** (!Reset) bağlı. Boş Reset pini "RESET input line undefined" hatası verir.
- **Kullanılmayan kesme girişleri boş bırakılamaz** ("INT Request input undefined"): Sender'da Int1–Int6 bir '1' sabitine, Receiver ve Bombe'de Int1–Int7 kendi Reset Generator hattına bağlı (reset bitince 1).
- **Saat:** simülasyonu başlattıktan sonra *Simulation → Enable Clock Animation* (**Ctrl+K**) ve alttaki hız çubuğu en sağa (22500 Hz). Kapalıyken işlemciler "Start-up Sequence 0/8"de bekler. Üç işlemci aynı saatle çalıştığı için yazılım UART'ı (Receiver ↔ Bombe) uyumlu kalır.

---

## CPU 1 – SENDER (sender.mc8)

### Girişler
| Port | Adres | Bit | Bağlantı |
|---|---|---|---|
| IC | 02h | 0 | **ACK** ← Receiver OA (bus) |
| IE | 04h | 0–4 | **HARF** dip anahtarı: harf kodu (A=0 … Z=25, 26 = boşluk → X) |
| IF | 05h | 1 | **TUSLAR** dip anahtarı: SEND |
| | | 2 | KEY (anahtar girme modu) |
| | | 3 | CLEAR |

TUSLAR anahtarları **yoklama (polling)** ile okunur ve yükselen kenarda (0→1) işlem yapılır: bir işlemi tekrar etmek için anahtarı kapatıp yeniden aç.

### Kesme (ENTER) – D flip-flop ile kenar yakalama
DMC8'in kesme girişi seviye tetiklemeli: buton doğrudan bağlanırsa basılı kaldığı sürece aynı harf defalarca yazılır. Bu yüzden:

```
   '1' ── D            Q  (boş)
   '1' ── PR
 ENTER ── Ck          /Q ──────────── Int7  (en yüksek öncelik, vektör 0038h)
 IntA ─┐
       AND ── CL
!Reset ┘   (ayrı Reset Generator)
```
- Basış (yükselen kenar) FF'yi 1 yapar → /Q = 0 → Int7 kesme isteği.
- İşlemci isteği kabul edince **IntA** FF'yi temizler, istek düşer.
- AND kapısı açılışta Reset ile de FF'yi temizler (yoksa FF tanımsız başlar).
- `sender.asm` içindeki `ORG 0038h` → `JP ISR` buraya karşılık gelir.

### Çıkışlar
| Port | Adres | Bağlantı |
|---|---|---|
| OB | 01h | **Matris sütun adresi** → PLAIN ve CIPHER ekranlarının A girişi (ortak) |
| OC / OD / OE | 02h–04h | **ROTOR L / M / R** göstergeleri |
| OF | 05h | bit0–3 DATA, bit4 DAV → Receiver IA (bus) |
| OG | 06h | **DURUM** LED: bit0 KEY modu, bit1 gönderiliyor, bit2 OK, bit3 LINK ERROR, bit4 tampon dolu |
| OH | 07h | **Matris veri** → PLAIN ve CIPHER ekranlarının D girişi (ortak). **wH** → iki ekranın Ck girişi |

PLAIN ve CIPHER aynı adres/veri hattını paylaşır. CIPHER ekranının *Address Offset* özelliği **0100.0000 (64)**: adres 0–59 PLAIN'e, 64–123 CIPHER'a yazılır. Programda `MBASE` değişkeni (0 veya 64) hangi ekrana çizildiğini seçer.

---

## CPU 2 – RECEIVER (receiver.mc8)

### Girişler
| Port | Adres | Bit | Bağlantı |
|---|---|---|---|
| IA | 00h | 0–3, 4 | DATA, DAV ← Sender OF (bus) |
| IB | 01h | 0–4 | **HARF-R** dip anahtarı: harf kodu |
| IC | 02h | 0 | **TUSLAR-R**: ENTER |
| | | 1 | KEY |
| | | 2 | CRIB (bilinen kelime gir / bitir) |
| | | 3 | BOMBE (başlat / devam) |
| | | 4 | NEXT (pencereyi kaydır; Bombe beklerken iptal) |
| ID | 03h | 0 | **SERİ RX** ← Bombe OA (bus) |

TUSLAR-R de yoklama ile, yükselen kenarda okunur (ENTER için anahtarı aç-kapa).

### Çıkışlar
| Port | Adres | Bağlantı |
|---|---|---|
| OA | 00h | bit0 **ACK** → Sender IC (bus) |
| OB | 01h | **Matris sütun adresi** → TEXT ekranının A girişi |
| OC | 02h | **Matris veri** → TEXT ekranının D girişi; **wC** → Ck |
| OF | 05h | **DURUM-R** LED: bit0 OK, bit1 CHK/çerçeve hatası, bit2 LINK zaman aşımı, bit3 KEY, bit4 CRIB, bit5 Bombe çalışıyor, bit6 anahtarı Bombe buldu, bit7 Bombe bulamadı |
| OG | 06h | bit0 **SERİ TX** → Bombe IA (bus) |

---

## CPU 3 – MINI-BOMBE (bombe.mc8)

### Girişler
| Port | Adres | Bit | Bağlantı |
|---|---|---|---|
| IA | 00h | 0 | **SERİ RX** ← Receiver OG (bus) |
| IB | 01h | 0–4 | **SOL ROTOR** dip anahtarı: bilinen sol rotor harfi |
| | | 5 | "sol rotor biliniyor" (1 = 676 aday, 0 = 17 576 aday) |

### Çıkışlar
| Port | Adres | Bağlantı |
|---|---|---|
| OA | 00h | bit0 **SERİ TX** → Receiver ID (bus) |
| OB / OC / OD | 01h–03h | **ADAY L / M / R** göstergeleri (arama sırasında akar) |
| OE | 04h | **KONUM SAYISI**: crib için geçerli konum sayısı |
| OF | 05h | **DURUM-B** LED: bit0 RX, bit1 ARAMA, bit2 BULUNDU, bit3 BULUNAMADI, bit4 SERİ HATA |

---

## İşlemciler arası kablolama

```
SENDER   OF (DATA b0-3, DAV b4) ──────► RECEIVER IA      (4 bit paralel + el sıkışma)
SENDER   IC (ACK b0)            ◄────── RECEIVER OA
RECEIVER OG (TX b0)             ──────► BOMBE    IA      (yazılım UART, 8N1)
RECEIVER ID (RX b0)             ◄────── BOMBE    OA
```

## Bilinen DcS tuhaflıkları

- **Esc** simülasyonu durdurur.
- ENTER push-button'a **normal tek tıkla** bas (basılı tutma). Saat en hızlıyken bir tıklama bazen kaybolur: PLAIN ekranında harf eklenmediyse bir kez daha tıkla.
- Saat en hızlıyken sağdaki anahtarlara tıklama bazen işlenmez: önce Ctrl+K ile saati durdur, anahtarı ayarla, sonra saati aç. **SOL ROTOR'u simülasyonu başlatır başlatmaz, saati açmadan ayarla.**
- Bir işlemci "Start-up Sequence 0/8"de kalırsa: Properties → Load Project ile .mc8'i yeniden yükle.
- Bir girişte "undefined input lines" hatası çıkarsa o bus'ı silip yeniden çiz (HARF-R'de böyle düzeldi).
