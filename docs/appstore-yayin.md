# App Store yayın rehberi (iPhone)

Damper yalnızca iPhone'da yayınlanıyor.

| # | Adım | Kim | Süre |
|---|------|-----|------|
| 1 | Apple Developer Program üyeliği ✅ | Geliştirici | — |
| 2 | Gizlilik politikasını internete koy ✅ | Claude | — |
| 3 | Xcode'da imzalama, ilk TestFlight sürümü ✅ | Claude | — |
| 4 | Gerçek iPhone'da deneme (aşağıdaki liste) | Geliştirici | 1–3 gün |
| 5 | App Store Connect: sayfa, gizlilik etiketi, yaş sınırı | Geliştirici (metinler hazır) | 1 saat |
| 6 | İncelemeye gönder | Geliştirici | genelde 1–2 gün |

App Store'da zorunlu bir kapalı test süresi yok.

## 1. Üyelik

- developer.apple.com/programs → **Enroll**. En kolayı iPhone'daki **Apple Developer** uygulamasından başvurmak (kimlik fotoğrafıyla doğrulama).
- **Bireysel** (Individual) üyelik yeterli; şirket (D-U-N-S) gerekmez. Mağazada satıcı adı olarak gerçek ad soyad görünür.
- Ücret yıllık (99 $ ya da Türkiye fiyatı). Yenilenmezse uygulama mağazadan kalkar.

## 2. Gizlilik politikası ve destek sayfası ✅

GitHub Pages'te yayında (kaynak `docs/`, iç notlar `_config.yml` ile dışarıda):
- Destek URL'si: https://denizgoksu.github.io/damper/
- Gizlilik (Türkçe): https://denizgoksu.github.io/damper/gizlilik
- Privacy (English): https://denizgoksu.github.io/damper/privacy
- İletişim: GitHub Issues. Ayrı bir destek e-postası açılırsa `docs/index.md` ve gizlilik metinlerine eklenecek.

## 3. Xcode ve TestFlight

- `ios/project.yml` içinde `DEVELOPMENT_TEAM` alanına takım kimliğini yaz, `cd ios && xcodegen`.
- Paket kimlikleri otomatik imzalamayla oluşur: `com.denizgoksu.damper` ve `.MessageFilter`. (`.Report` eklentisi 1.0'da yok: Apple bir SMS bildirim numarası zorunlu tutuyor; Damper bildirilen mesajı hiçbir yere göndermediği için çıkarıldı.)
- App Group: `group.com.denizgoksu.damper` (üç hedefte de açık). Xcode "Automatically manage signing" ile kendisi kaydeder.
- Product › Archive › Distribute App › App Store Connect › Upload. Yükleme sonrası TestFlight'ta 10–30 dk içinde görünür.
- Her yeni yüklemede `ios/project.yml` içindeki `CURRENT_PROJECT_VERSION` bir artmalı.

Yayından önce:
- [x] "Açık kaynak" yazısı doğru: kod https://github.com/DenizGoksu/damper adresinde, GPL-3.0.
- [x] `NSAllowsLocalNetworking` kaldırıldı (localhost zaten ATS dışında).
- [x] Gizlilik manifesti (`PrivacyInfo.xcprivacy`) üç hedefte de var: UserDefaults gerekçeleri CA92.1 + 1C8F.1, veri toplama yok.
- [x] Sürüm 1.0.0; Info.plist'ler `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` ayarlarını okuyor (önceden sabit 1.0/1 yazıyordu).

## 4. Gerçek iPhone'da deneme listesi

Simülatörde SMS gelmediği için bunlar ancak telefonda denenebilir. Test SMS'lerini **rehberde kayıtlı olmayan** bir numaradan gönder (Apple rehberdeki kişilerin mesajlarını filtreye hiç göstermez).

- [ ] Ayarlar › Uygulamalar › Mesajlar › Bilinmeyen ve Spam › SMS Filtreleme › Damper seçilebiliyor.
- [ ] Bahis mesajı ("500 TL deneme bonusu! Giriş: ornekbet123.com") **İstenmeyen**'e düşüyor, bildirim gelmiyor.
- [ ] Sahte kargo ("Gönderiniz teslim edilemedi… turkiye.gov.tr-teslimat.com") **İstenmeyen**'e düşüyor.
- [ ] Normal kargo/banka mesajı **İşlemler**'e, mağaza reklamı **Promosyon**'a gidiyor; bildirimleri geliyor.
- [ ] Kurallarım'a "bet" ekleyince, içinde "bet" geçen yeni mesaj İstenmeyen'e gidiyor (filtre listeyi okuyabiliyor mu).
- [ ] Rehberdeki birinin mesajı hiç etkilenmiyor.

## 5. App Store Connect

Kayıt açıldı: paket `com.denizgoksu.damper`, SKU `damper-ios`, birincil dil Türkçe. Metinler `docs/magaza.md`'de.

### Uygulama Bilgileri (App Information)
- **Ad:** Türkçe `Damper: SMS Filtresi`. (Kayıtta `Damper - SMS Filtresi` girildi; App Store'da Türkçe aramada "filtresi" geçmesi yeterli, istenirse değiştirilir.)
- **Alt başlık:** `Bahis ve dolandırıcılık engeli`
- **Kategori:** Utilities (Araçlar), ikincil yok.
- **Gizlilik Politikası URL'si:** https://denizgoksu.github.io/damper/gizlilik
- **Yaş sınırı:** Anketteki her soru **Yok / Hayır** (2025–2026'da eklenen sosyal medya, tıbbi, uygulama içi kontrol soruları dahil). Kumar: uygulama kumar içermiyor, kumar reklamlarını engelliyor → Yok. Beklenen sonuç **4+**.
- **İngilizce dil ekle** (sağ üstteki dil menüsü › English (U.S.)): ad `Damper - SMS Filter`, alt başlık ve metinler `magaza.md`'deki İngilizce bölümden, gizlilik URL'si https://denizgoksu.github.io/damper/privacy.

### Fiyatlandırma ve Kullanılabilirlik
- **Fiyat:** Ücretsiz.
- **Ülkeler:** İlk sürümde yalnızca **Türkiye**. AB ülkeleri seçilirse Apple "DSA tüccar durumu" ister; tüccar seçilirse adres ve telefon mağazada herkese açık görünür. Uygulama Türkiye'ye özel olduğu için gerek yok.
- **Apple Silicon Mac'lerde iPhone uygulaması:** Filtrenin Mac'te çalıştığı denenene kadar **kapalı**. TestFlight (Mac) ile denendikten sonra açılabilir.

### Uygulama Gizliliği (App Privacy)
- **Data Not Collected** (Veri toplanmıyor).
- Uygulama internete yalnızca herkese açık kelime listesini GitHub'dan indirmek için bağlanıyor (günde en fazla bir kez, hiçbir bilgi göndermeden). Bildirim sunucusu (`Config.apiBase`) yayın sürümünde kapalı.
- İleride mesaj bildirme açılırsa etiket: *User Content › Other User Content*, Not Linked to You, tracking yok, amaç App Functionality.

### 1.0 sürüm sayfası
- **Ekran görüntüleri (6,9 inç, 1320×2868):** `docs/appstore-gorseller/1-istenmeyen.png` … `4-kurallar.png`. İngilizce sayfada da aynıları kullanılabilir. Yeniden üretmek: `python3 docs/appstore-gorseller/uret.py`.
- **Tanıtım metni, açıklama, anahtar kelimeler:** `magaza.md`.
- **Destek URL'si:** https://denizgoksu.github.io/damper/ · **Pazarlama URL'si:** boş bırakılabilir.
- **Telif hakkı:** `2026 Murat Deniz Demir` (Apple hesabındaki ad).
- **Yapı:** TestFlight'ta denenen son derleme.
- **Yayın:** "Onaydan sonra elle yayınla" seçilirse onay geldiğinde gün seçilebilir.
- **Şifreleme:** `ITSAppUsesNonExemptEncryption = false` ayarlı; soru sorulmaz.
- **Demo hesabı:** gerekmiyor (giriş yok). **İletişim bilgisi:** ad, telefon, e-posta (sadece Apple görür).

**İnceleme notu (App Review Information › Notes, İngilizce):**

> Damper is an SMS filter for users in Turkey. It sorts SMS from unknown senders using Apple's Message Filter extension (ILMessageFilterExtension): illegal gambling ads and fraud messages go to Junk; legitimate transactional messages (deliveries, banks, OTP codes) go to Transactions; normal store ads go to Promotions. Classification runs entirely on the device (keyword rules plus a small bundled model); the filter extension has no network access. The app's only network request is downloading the public keyword list (rules.json) from the app's open-source GitHub repository (github.com/DenizGoksu/damper) at most once a day; nothing is uploaded. No account, ads, analytics or in-app purchases.
>
> How to test: Settings › Apps › Messages › Unknown & Spam › SMS Filtering › Damper. Because test SMS are hard to send to a review device, the app's "Test" tab ("Dene" in Turkish) runs the exact same classifier: paste e.g. "500 TL deneme bonusu hesabinda! Giris: ornekbet123.com" to see it routed to Junk, or "Yurtici Kargo: 123456789012 numarali gonderiniz dagitima cikti." to see it routed to Transactions › Orders. "Attack mode" on the main screen temporarily sends all SMS from unknown senders to Junk (except verification codes, deliveries and bank messages) and switches itself off after the chosen number of hours. The UI is available in Turkish and English.

## Bilinen sınırlar

- Apple yalnızca rehberde kayıtlı olmayan göndericilerin mesajlarını filtreye gösterir; iMessage'lara filtre uygulanmaz.
- Filtre bir mesajı yalnızca klasöre yönlendirebilir; silemez.
- İstenmeyen, İşlemler ve Promosyon klasörleri Mesajlar'da sol üstteki filtre menüsünde görünür.
