# Damper

Bahis ve kumar SMS'lerini engelleyen ücretsiz, reklamsız, açık kaynak iPhone uygulaması.

- **Telefonda çalışır.** Mesajların hiçbir sunucuya gönderilmez.
- **Silmez, ayırır.** Engellenen mesajlar "İstenmeyen" kutusuna gider; istersen geri alırsın.
- **Normal mesajlara dokunmaz.** Kargo, banka şifresi, alışveriş bildirimleri özellikle korunur.
- **Toplulukla güncellenir.** Yeni bir bahis mesajı mı geldi? Bildir, listeye ekleyelim.

## Nasıl çalışır?

Her mesaj puanlanır, puan eşiği (10) geçerse engellenir. Tek bir kelime ("bonus", "kazan") yetmez; birden fazla işaret bir araya gelmelidir:

- "deneme bonusu", "freespin", "çekim ver", "aynı site farklı isim" gibi ifadeler
- bilinen bahis sitesi adları ve "-bet" ile biten adlar
- kısaltılmış linkler (t.ly, s.gy…) ve şüpheli alan adları
- "kargo", "doğrulama kodu", "siparişiniz" gibi ifadeler puanı **düşürür**

Filtreyi atlatma hileleri de çözülür: `B0NU$`, `D E N E M E`, `BEDAAVA`, Kiril harfli `Саsіnо`, `𝐁𝐎𝐍𝐔𝐒`, `cutt. ly` gibi boşluklu linkler.

## Katkı

Kelime listesi: [`Sources/FilterCore/Resources/rules.json`](Sources/FilterCore/Resources/rules.json)
Test mesajları: [`Sources/FilterCore/Resources/samples.json`](Sources/FilterCore/Resources/samples.json)

- Engellenmeyen bir bahis mesajı → **Issues › Kaçan spam**
- Yanlışlıkla engellenen normal mesaj → **Issues › Yanlış engelleme**

Kelime listesine yapılan her değişiklik, `samples.json`'daki tüm mesajlarla otomatik test edilir: tüm spam örnekleri yakalanmalı, hiçbir normal mesaj engellenmemeli. Uygulamalar da yeni listeyi indirdiklerinde aynı kontrolü yapar; geçemeyen liste kullanılmaz.

## Geliştirme

```sh
swift test                                   # filtre testleri (iOS motoru)
swift run kontrol "mesaj metni"              # bir mesajı dene
cd ios && xcodegen && open Damper.xcodeproj  # iOS uygulaması
python3 training/veri_uret.py && swift run -c release egit   # akıllı filtreyi yeniden eğit
python3 docs/appstore-gorseller/uret.py      # App Store ekran görüntüleri
```

| Klasör | İçerik |
|---|---|
| `Sources/FilterCore` | Filtre motoru (Swift), kural seti ve test mesajları |
| `ios/` | iOS uygulaması ve mesaj filtresi eklentisi |
| `training/` | Akıllı filtre eğitim verisi üreticisi; model `Sources/FilterCore/Resources/model.json` |

## Gizlilik

Bkz. [Gizlilik Politikası](docs/gizlilik.md). Kısaca: hiçbir veri toplanmaz.

## Mesaj bildirme ve yapay zekâ (server/)

Uygulamadaki "Bahis mesajı bildir" ekranı, kişisel bilgileri silinmiş metni `server/` klasöründeki Cloudflare Worker'a gönderir:

1. Claude mesajı inceler: bahis mi, değil mi; bahisse marka/alan adı/ifade önerir.
2. Bir öneri **en az 3 farklı kişi** tarafından bildirilince, 6 saatte bir çalışan görev GitHub'da bir PR açar (rules.json + test mesajları).
3. CI testleri hiçbir normal mesajın engellenmediğini kontrol eder; **birleştirme her zaman insan onayıyla** yapılır.
4. Yanlış engelleme bildirimleri özet issue olarak açılır.

```bash
cd server && npm install
npx wrangler d1 execute damper --local --file=schema.sql
npx wrangler dev --port 8788   # uygulamaların debug sürümü buraya bağlanır
npm test
```

## Engellenen türler

| Tür | Örnek | Nasıl yakalanır |
|---|---|---|
| Bahis / kumar | deneme bonusu, freespin, site adları | kelime, kalıp, link puanları |
| Dolandırıcılık | sahte PTT/kargo "adres eksik", HGS borcu, e-Devlet zam farkı, banka "hesap bloke" | **kurum taklidi**: mesaj bir kurumun adını kullanıp linki o kurumun gerçek adresine gitmiyorsa; normal numaradan gelmesi ek puan |
| Yasa dışı kredi | kefilsiz kredi, sicile bakılmaksızın | kelime ve kalıp |
| Sahte yatırım / iş | VIP borsa grubu, garantili kazanç, beğenerek para kazan | kelime ve kalıp |

Gerçek kurumların adresleri `rules.json` → `impersonation.brands` içinde. Kurum taklidi tespit edilirse "kargo", "gönderiniz" gibi güvenli kelimeler mesajı kurtaramaz. Normal reklamlar (Trendyol, banka kampanyaları) engellenmez.

## Lisans

Kod [GNU GPL v3](LICENSE) ile lisanslıdır: okuyabilir, değiştirebilir ve paylaşabilirsin; ama bu kodu kullanan ya da değiştiren bir uygulamayı dağıtırsan onun kaynak kodunu da aynı lisansla açman gerekir. Kapalı kaynak bir kopya yapılamaz.

"Damper" adı ve logosu bu lisansın kapsamında değildir. Kendi sürümünü yayınlarsan farklı bir ad ve simge kullan.
