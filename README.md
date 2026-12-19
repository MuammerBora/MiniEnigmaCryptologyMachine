# MINI-ENIGMA LINK – 3 × DMC8 ile Enigma + Mini-Bombe (Deeds)

Mikroişlemciler ve Mikrodenetleyiciler dersi final projesi. Sistem Deeds-DcS'de üç tane DMC8 mikrobilgisayarla simüle edilir. Yazılımın tamamı DMC8 Assembly'dir.

| İşlemci | Rolü | Kullandığı teknik |
|---|---|---|
| **CPU 1 – SENDER** | Harf girilir, Enigma ile şifrelenir (rotor I-II-III, yansıtıcı B, çift adım), şifreli mesaj gönderilir | **Kesme** (ENTER → Int7 → 0038h), **polling**, **çift yönlü handshake** (DAV/ACK) |
| **CPU 2 – RECEIVER** | Çerçeveyi alır, doğrular, anahtarla çözer, LED matris ekranda harf harf gösterir. Anahtar bilinmiyorsa bilinen kelimeyi (crib) Bombe'ye gönderir | **Handshake** (alıcı tarafı), **polling**, **asenkron seri** (yazılım UART) |
| **CPU 3 – MINI-BOMBE** | Anahtarı bilmeden bulur: önce imkansız crib konumlarını eler, sonra adayları tarar, sonucu geri gönderir | **Asenkron seri**, polling |

## Dosyalar

```
MiniEnigmaLink.pbs          Deeds-DcS devresi (3 işlemci + anahtarlar + LED matris ekranlar + göstergeler)
sender.mc8 receiver.mc8 bombe.mc8   Deeds-McE projeleri (Enhanced ayarlı başlık + kaynak) → DcS'ye yüklenen
asm/        sender.asm  receiver.asm  bombe.asm   (aynı kaynaklar, başlıksız)
docs/       baglanti_rehberi.md  tasarim.md
test/       Python test düzeneği (3 CPU'yu birlikte çalıştırır)
```

## Çalıştırma (Deeds-DcS)

1. `MiniEnigmaLink.pbs` dosyasını aç. Üç işlemciye `.mc8` projeleri yüklüdür (gerekirse işlemcinin Properties → Load Project).
2. Simülasyonu başlat (▷).
3. Bombe kullanılacaksa **SOL ROTOR** anahtarlarını şimdi, saati açmadan ayarla.
4. **Ctrl+K** (Enable Clock Animation) ve alttaki hız çubuğunu en sağa çek. Üç işlemcinin talimat satırı akmaya başlar.
5. Esc'e basma: simülasyonu durdurur.

### Ekranlar

Metinler üç **LED matris ekranda (8×64)** normal harflerle görünür; her ekranda 10 harf yer alır:

| Ekran | Nerede | Ne gösterir |
|---|---|---|
| **PLAIN** (beyaz) | Sender altı | Yazılan düz metnin son 9 harfi + **altı çizili** harf = şu an anahtarlarda seçili harf (ENTER'a basınca eklenecek olan) |
| **CIPHER** (kırmızı) | PLAIN altı | Şifreli metnin son 10 harfi |
| **TEXT** (beyaz) | Receiver altı | Çözülmüş metin, 10 harflik pencere (NEXT ile kayar). KEY/CRIB modunda girilen harfleri gösterir |

Rotor ve Bombe göstergeleri hex kalır: A=00 … Z=19. Dip anahtarlarda **en üstteki anahtar bit 0**'dır.

### Harf kodları (5 anahtar, üstten alta bit0…bit4)

| Harf | Kod | Hex | Harf | Kod | Hex | Harf | Kod | Hex |
|---|---|---|---|---|---|---|---|---|
| A | 00000 | 00 | J | 01001 | 09 | S | 10010 | 12 |
| B | 00001 | 01 | K | 01010 | 0A | T | 10011 | 13 |
| C | 00010 | 02 | L | 01011 | 0B | U | 10100 | 14 |
| D | 00011 | 03 | M | 01100 | 0C | V | 10101 | 15 |
| E | 00100 | 04 | N | 01101 | 0D | W | 10110 | 16 |
| F | 00101 | 05 | O | 01110 | 0E | X | 10111 | 17 |
| G | 00110 | 06 | P | 01111 | 0F | Y | 11000 | 18 |
| H | 00111 | 07 | Q | 10000 | 10 | Z | 11001 | 19 |
| I | 01000 | 08 | R | 10001 | 11 | boşluk | 11010 | 1A (→ X) |

(Tablodaki "Kod" soldan sağa bit4…bit0'dır; anahtarlarda ise bit0 en üsttedir.)

## Örnek senaryo (sunum akışı)

Mesaj, tarihteki gibi Almanca bir hava raporu: `WETTERHEUTEKLAR` ("Hava: bugün açık", 15 harf). Boşluk yerine bitişik yazılır. Harf harf anahtar ayarları için `docs/DEMO_KARTI.md`.

1. **Şifreleme.** Varsayılan anahtar her iki tarafta **MBD**. Sender'da HARF anahtarlarını ayarla: PLAIN ekranında seçtiğin harf altı çizili görünür. Doğruysa ENTER'a **tek tıkla** bas. Harf PLAIN'e eklenir, şifresi CIPHER'da çıkar, ROTOR L/M/R döner. Şifreli metin: `BHPEHNDDZKYUOBF`.
2. **Gönderme.** BUTTONS'ta SEND anahtarını aç. Receiver'da OK LED'i yanar, TEXT ekranında `WETTERHEUT` görünür; NEXT ile pencere kayar (`…EKLAR`).
3. **Bombe (anahtar bilinmiyormuş gibi).** Receiver'da CRIB'i aç, `WETTER` harflerini LETTER-R + ENTER (aç-kapa) ile gir (TEXT ekranında görünür), CRIB'i tekrar aç-kapa ile bitir. LEFT ROTOR = M (01100) + "biliniyor" (bit5) ayarlıyken BOMBE'yi aç.
   - POSITIONS: crib'in olabileceği konum sayısı (bu örnekte 09).
   - CAND L/M/R akar; bulununca **0C 01 03 = MBD** görünür, anahtar Receiver'a döner ve TEXT ekranında metin çözülür (yaklaşık 1 dakika).
4. **Yanlış durak ve DEVAM.** Kısa crib'le yanlış bir anahtar da crib'i üretebilir. Çözüm anlamsızsa BOMBE'ye tekrar bas: Bombe aramaya kaldığı yerden devam eder (gerçek Bombe'deki "stop → kontrol → devam").

Uzun örnek: `WETTERBERICHTHEUTEKLARUNDSONNIG` (31 harf) → `BHPEHNWDFVSAQUGKJVBFKGOFXEMBTJI`.

## Test düzeneği

`test/` klasöründeki Python araçları Deeds'ten bağımsız bir kontrol sağlar:

- `dmc8asm.py`: yalnızca DMC8'de bulunan komutları kabul eden küçük bir assembler. JR, DJNZ, IM, RETI, EXX ve blok komutlarını reddeder.
- `sim.py`: üç işlemciyi aynı anda çalıştırır (Z80 uyumlu çekirdek, `pip install z80`). Portları DcS kablolamasıyla birebir bağlar.
- `enigma_ref.py`: referans Enigma. AAA anahtarıyla AAAAA → BDZGO; MBD ile HAVA → PIHG.
- `matrix_gen.py`: 5×7 harf yazı tipi ve LED matris çizim rutinleri (DRAW_CELL, DRAW_DIFF; yalnızca değişen harfi yeniden çizer).
- `test1.py`, `test2.py`, `test3.py`, `test_mat.py`, `test_mem.py`: uçtan uca senaryolar, matris ekran içeriği, bellek/ROM koruması, Bombe, hata durumları (kopuk hat, dolu tampon, konumun hiç kalmaması).

```
cd test
pip install z80
python build.py      # src/ + Enigma çekirdeği -> asm/
python test1.py
python test2.py MBD WETTERBERICHTHEUTEKLARUNDSONNIG WETTER 1
python test3.py
```
