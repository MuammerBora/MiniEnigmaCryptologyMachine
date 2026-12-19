# DEMO KARTI – WETTERHEUTEKLAR

Anahtarlarda **en üstteki = bit 0**. Tabloda anahtarlar **üstten alta** yazıldı: `1` = açık, `0` = kapalı.
Her harfte yalnızca **Değiştir** sütunundaki anahtarlara tıkla (önceki harfe göre). PLAIN ekranında altı çizili harf doğruysa ENTER'a tek tıkla.

Başlangıç: bütün HARF anahtarları kapalı (A). Anahtar her iki tarafta **MBD** (açılışta hazır).

| # | Harf | Anahtarlar (üst→alt) | Değiştir (üstten sıra no.) | CIPHER'da çıkacak |
|---|---|---|---|---|
| 1 | **W** | `0 1 1 0 1` | 2, 3, 5 | B |
| 2 | **E** | `0 0 1 0 0` | 2, 5 | H |
| 3 | **T** | `1 1 0 0 1` | 1, 2, 3, 5 | P |
| 4 | **T** | `1 1 0 0 1` | — (aynı harf, sadece ENTER) | E |
| 5 | **E** | `0 0 1 0 0` | 1, 2, 3, 5 | H |
| 6 | **R** | `1 0 0 0 1` | 1, 3, 5 | N |
| 7 | **H** | `1 1 1 0 0` | 2, 3, 5 | D |
| 8 | **E** | `0 0 1 0 0` | 1, 2 | D |
| 9 | **U** | `0 0 1 0 1` | 5 | Z |
| 10 | **T** | `1 1 0 0 1` | 1, 2, 3 | K |
| 11 | **E** | `0 0 1 0 0` | 1, 2, 3, 5 | Y |
| 12 | **K** | `0 1 0 1 0` | 2, 3, 4 | U |
| 13 | **L** | `1 1 0 1 0` | 1 | O |
| 14 | **A** | `0 0 0 0 0` | 1, 2, 4 | B |
| 15 | **R** | `1 0 0 0 1` | 1, 5 | F |

Sonuç: PLAIN `HEUTEKLAR` + imleç, CIPHER `NDDZKYUOBF` (son 10 harf). Tam şifre: `BHPEHNDDZKYUOBF`.

BUTTONS'ta SEND anahtarını (üstten 2.) aç → Receiver TEXT ekranında `WETTERHEUT`. 
NEXT (BUTTONS-R üstten 5.) aç-kapa → `RHEUTEKLAR`, `EKLAR`.

## Bombe ile anahtarı bul (crib = WETTER)
LEFT ROTOR (Bombe'nin solundaki anahtarlar): üstten 3, 4 ve 6. anahtarları aç (0 0 1 1 0 1).
Bu, "sol rotorun M olduğunu biliyoruz" demek; bilmeseydik arama saatler sürerdi.

BUTTONS-R'de CRIB'i (3.) aç-kapa. TEXT ekranında altı çizili imleç çıkar.
1- W harfini LETTER-R anahtarlarında seç.  
2- Sonra ENTER-R'yi (1.) aç-kapa. E, T, T, E, R için de aynısını yap; ekranda WETTER oluşur.
3- E T T E R içinde devam et


1- BOMBE'yi (4.) aç-kapa. açtıktan sonra::
POSITIONS dolar: kısa cümlede 09, uzun cümlede 15. 
Bu, WETTER'ın durabileceği yer sayısı; 
Enigma bir harfi kendisine şifrelemediği için diğer yerler elenir.
CAND L/M/R hızla değişir: Bombe anahtarları tek tek deniyor.
Yaklaşık 1 dakika sonra 0C 01 03 = M B D'de durur. 
Receiver'da "Bombe buldu" LED'i yanar ve metin bulunan anahtarla çözülür.

##OLMAMA DURUMLARINDA::
- Harf eklenmedi: ENTER'a bir kez daha tıkla (saat hızlıyken tıklama kaybolabiliyor).
- Yanlış harf girdin: BUTTONS'ta CLEAR (üstten 4.) aç-kapa → mesaj silinir, rotorlar MBD'ye döner.
- Bombe takıldı: Bombe Reset Generator'üne iki kez tıkla, Receiver'da NEXT, sonra BOMBE'yi yeniden aç.

##Uzun cümle: WETTERBERICHTHEUTEKLARUNDSONNIG (31 harf)

Anlamı: "Hava raporu: bugün açık ve güneşli". Önce CLEAR ile mesajı sil (rotorlar MBD'ye döner), HARF anahtarlarını hepsi kapalıya getir.

| # | Harf | Anahtarlar (üst→alt) | Değiştir | CIPHER |
|---|---|---|---|---|
| 1 | **W** | `0 1 1 0 1` | 2, 3, 5 | B |
| 2 | **E** | `0 0 1 0 0` | 2, 5 | H |
| 3 | **T** | `1 1 0 0 1` | 1, 2, 3, 5 | P |
| 4 | **T** | `1 1 0 0 1` | — (sadece ENTER) | E |
| 5 | **E** | `0 0 1 0 0` | 1, 2, 3, 5 | H |
| 6 | **R** | `1 0 0 0 1` | 1, 3, 5 | N |
| 7 | **B** | `1 0 0 0 0` | 5 | W |
| 8 | **E** | `0 0 1 0 0` | 1, 3 | D |
| 9 | **R** | `1 0 0 0 1` | 1, 3, 5 | F |
| 10 | **I** | `0 0 0 1 0` | 1, 4, 5 | V |
| 11 | **C** | `0 1 0 0 0` | 2, 4 | S |
| 12 | **H** | `1 1 1 0 0` | 1, 3 | A |
| 13 | **T** | `1 1 0 0 1` | 3, 5 | Q |
| 14 | **H** | `1 1 1 0 0` | 3, 5 | U |
| 15 | **E** | `0 0 1 0 0` | 1, 2 | G |
| 16 | **U** | `0 0 1 0 1` | 5 | K |
| 17 | **T** | `1 1 0 0 1` | 1, 2, 3 | J |
| 18 | **E** | `0 0 1 0 0` | 1, 2, 3, 5 | V |
| 19 | **K** | `0 1 0 1 0` | 2, 3, 4 | B |
| 20 | **L** | `1 1 0 1 0` | 1 | F |
| 21 | **A** | `0 0 0 0 0` | 1, 2, 4 | K |
| 22 | **R** | `1 0 0 0 1` | 1, 5 | G |
| 23 | **U** | `0 0 1 0 1` | 1, 3 | O |
| 24 | **N** | `1 0 1 1 0` | 1, 4, 5 | F |
| 25 | **D** | `1 1 0 0 0` | 2, 3, 4 | X |
| 26 | **S** | `0 1 0 0 1` | 1, 5 | E |
| 27 | **O** | `0 1 1 1 0` | 3, 4, 5 | M |
| 28 | **N** | `1 0 1 1 0` | 1, 2 | B |
| 29 | **N** | `1 0 1 1 0` | — (sadece ENTER) | T |
| 30 | **I** | `0 0 0 1 0` | 1, 3 | J |
| 31 | **G** | `0 1 1 0 0` | 2, 3, 4 | I |

Tam şifre: `BHPEHNWDFVSAQUGKJVBFKGOFXEMBTJI`. Receiver TEXT: `WETTERBERI`; NEXT her basışta 5 harf kaydırır (`RBERICHTHE` …). Bombe'de bu cümleyle POSITIONS = 21 (hex 15) görünür.


###ROTOR DEĞİŞİMİ

1. Sender:
BUTTONS’ta 3. anahtarı (KEY) aç-kapa.
Sonra 3 harfi LETTER + ENTER ile gir. STATUS’ta KEY LED’i söner, 
ROTOR göstergelerinde yeni anahtar görünür.

2. Receiver:
BUTTONS-R’de 2. anahtarı (KEY) aç-kapa. 
Aynı 3 harfi LETTER-R ile seç ve her harften sonra ENTER-R’yi aç-kapa yap.

3. Bombe: 
LEFT ROTOR’u yeni anahtarın ilk harfine göre ayarla ve 6. anahtarı açık bırak. 
Q için üstten 000011 + 6. açık.
