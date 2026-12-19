# Tasarım Notları (rapor için temel)

## 1. Senaryo
İki istasyon Enigma ile şifreli haberleşir. Üçüncü bir işlemci, 1940'lardaki Bletchley Park Bombe'sinin küçük bir modelidir: anahtarı bilmeden, yalnızca mesajda geçtiği bilinen bir kelimeden (crib) yola çıkarak başlangıç anahtarını bulur. Tarihte en çok kullanılan crib "WETTERBERICHT" (hava raporu) idi. Bu projede de mesaj Almanca bir hava raporudur (`WETTERBERICHTHEUTEKLARUNDSONNIG`) ve crib **WETTER**'dır. Bletchley Park'ta da mesajlar Almanca çözülür, çeviriyi ayrıca çevirmenler yapardı.

## 2. Donanım
- 3 × DMC8 Microcomputer (Enhanced). Port eşlemesi için `baglanti_rehberi.md`'ye bak.
- Sender ↔ Receiver: 4 bit veri + DAV + ACK = 6 tel, paralel, 4 fazlı el sıkışma.
- Receiver ↔ Bombe: 2 tel (TX/RX), asenkron seri, 8N1, LSB önce, boşta 1.
- ENTER butonu → D flip-flop (kenar yakalama) → Int7. **IntA** FF'yi temizler (AND kapısıyla açılışta Reset de temizler). Böylece buton basılı tutulsa da tek bir kesme oluşur.
- Metinler LED matris ekranlarda (8×64) normal harflerle: 5×7 yazı tipi ROM'da tablo (`FONT`), her harf 5 bayt. Ekran tamponu RAM'de tutulur ve yalnızca değişen harfler yeniden çizilir (`DRAW_DIFF`), böylece ana döngü hızlı kalır. Seçili harf altı çizili gösterilir (bit7 = alt çizgi).
- Rotor/aday göstergeleri iki haneli hex (harf kodu 00–19, FF = boş); anahtarlar 8'li dip anahtar; durum LED dizileri.

## 3. Protokoller

### 3.1 Paralel çerçeve (Sender → Receiver)
`STX(02h) · LEN · harf₁…harf_LEN (ASCII) · CHK · ETX(03h)`
CHK = (LEN + harflerin toplamı) mod 256. Her bayt iki yarım-bayt olarak gider, önce yüksek yarı.

Her yarım-bayt için:

| Adım | Sender | Receiver |
|---|---|---|
| 1 | veriyi yaz, **sonra** DAV=1 (veri hatta oturduktan sonra) | DAV=1'i bekler |
| 2 | ACK=1'i bekler | veriyi okur, ACK=1 |
| 3 | DAV=0 | DAV=0'ı bekler |
| 4 | ACK=0'ı bekler | ACK=0 |

Her bekleme 16 bitlik bir sayaçla zaman aşımına bağlıdır. Sender'da zaman aşımı LINK ERROR LED'ini, Receiver'da LINK zaman aşımı LED'ini yakar. Hatalı LEN, CHK ya da ETX çerçeve hatası LED'ini yakar.

### 3.2 Seri çerçeveler (Receiver ↔ Bombe)
- İstek: `STX · CRIB_LEN · crib · MSG_LEN · metin · SL SM SR · CHK · ETX`
  SL SM SR, aramanın başlayacağı anahtardır: ilk istekte AAA, "devam" isteğinde son bulunan anahtar + 1.
- Cevap: `STX · 'F'/'N' · L M R · POZ · CHK · ETX`
  POZ, crib'in metinde bulunduğu konumdur. Receiver penceresini oraya açar.
- Bit süresi `BITK` döngüsüyle üretilir. Alıcı, başlangıç bitinin ortasında (yarım bit gecikmesiyle) tekrar örnekleyip paraziti eler. Bitiş biti 0 gelirse çerçeve hatası verir.

## 4. Mini-Bombe algoritması
1. **Konum eleme.** Enigma bir harfi asla kendisine şifrelemez. Crib'in herhangi bir harfi, aynı konumdaki şifreli harfle aynıysa o konum imkansızdır. Kalan konumlar `VALID[]` dizisinde işaretlenir ve sayıları hex göstergede görünür.
2. **Aday tarama.** Her aday başlangıç anahtarı için metin, son geçerli konum + crib uzunluğuna kadar çözülür. Sonra geçerli konumların her birinde crib aranır; ilk uymayan harfte o konumdan çıkılır.
3. **Arama uzayı.** Sol rotor biliniyorsa 26 × 26 = 676 aday, bilinmiyorsa 26³ = 17 576 aday taranır. Gerçek Bletchley'de de operatör alışkanlıklarından gelen ipuçlarıyla arama daraltılıyordu.
4. **Yanlış durak.** 4 harflik crib için yanlış bir anahtarın tesadüfen crib üretme olasılığı konum başına 1/26⁴'tür. 17 576 aday ve yaklaşık 20 konumla bu, tam aramada beklenen ~0,8 yanlış durak eder. Sistem bunu "DEVAM" ile çözer. Daha uzun crib (ör. `HAVA DURUMU`) yanlış durağı pratikte sıfıra indirir.
5. **Eşdeğer anahtarlar.** Çift adım yüzünden örneğin QDV ve QEV ilk harften sonra aynı konumlardan geçer. Bombe hangisini bulursa bulsun metnin yalnızca ilk harfi farklı çıkar.

## 5. Ölçümler (test düzeneğinde, T-durumu = saat çevrimi)
| Durum | Süre |
|---|---|
| Sender'da bir harf (kesmeden şifreli harfin tampona yazılmasına kadar) | ~0,9 bin T |
| Bombe, 23 harflik metin, sol rotor biliniyor, anahtar QDV (100. aday) | ~3,1 M T |
| Bombe, 26 harflik metin, tam arama: ilk (yanlış) durak KNB | ~227 M T |
| Aynı arama, DEVAM ile doğru anahtar MBD | +34 M T |
| Bombe, HAVA/PIHG, crib HAVA, sol rotor M biliniyor → MBD | ~0,3 M T (DcS'te ~20 sn) |
| Bombe, 31 harflik Almanca metin, crib WETTER (21 konum), sol rotor biliniyor → MBD, ilk durakta doğru | ~1,45 M T (DcS'te tahmini 1,5–2 dk) |
| Aynı metin, tam arama (sol rotor bilinmiyor) | ~288 M T (DcS'te saatler) |

DcS'de gerçek süre simülasyon hızına bağlıdır (ölçüm: yaklaşık 15 bin T/sn). Sunumda "sol rotor biliniyor" modu kullanılmalı.

**DcS'de doğrulandı (19 Aralık):** HAVA → PIHG, gönderim, Receiver'da çözüm; crib HAVA ile Bombe MBD'yi buldu ve Receiver metni çözdü.

## 6. Kitaptaki örneklerden farklar (özgün kısımlar)
- Örneklerde tek bir işlemci ve basit G/Ç vardır. Bu projede **üç işlemci** iki farklı iletişim yöntemiyle (paralel handshake ve asenkron seri) birbirine bağlıdır ve **dört tekniğin dördü de** kullanılır.
- El sıkışmada **zaman aşımı**, **çerçeve yapısı**, **checksum** ve hata LED'leri vardır. Kopuk hat ve bozuk çerçeve test edilmiştir.
- Kesme **kenar yakalamalı** (D flip-flop + !INTA ile temizleme). Basılı tutulan butonun yarattığı tekrar sorunu donanımla çözülmüştür.
- Uygulama alanı kriptografi: tablo tabanlı mod-26 aritmetiği ve gerçek Enigma çift adım davranışı.
- Bombe: imkansız konum eleme, kilometre sayacı tarzı aday sayımı ve "stop → devam" protokolü.
- Kod, DMC8'in alt küme olmasına göre yazılmıştır: RETI yerine `EI` + `RET`, JR ve DJNZ yerine `JP` ile döngü, IX/IY yerine HL + DE indeksleme. Ayrı bir assembler'la yalnızca DMC8 komutları kullanıldığı denetlenmiştir.

## 7. Deeds'te doğrulananlar
- Bellek: ROM 8K 0000h–1FFFh, RAM 8K E000h–FFFFh (Enhanced varsayılanı). Yığın 0000h'den başlar, ilk PUSH FFFFh/FFFEh'ye yazar.
- Int7 → 0038h vektörü DcS'te çalıştı (ENTER başına tek harf).
- Reset pinleri ve kullanılmayan Int1–Int7 girişleri boş bırakılamıyor (tanımsız giriş hatası); devrede bağlandı (`baglanti_rehberi.md`).
- Etiket uzunluğu: en uzun etiket 11 karakter; Deeds-McE üç dosyayı da hatasız derledi.
