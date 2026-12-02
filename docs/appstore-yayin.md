# App Store yayın rehberi (iPhone)

Damper yalnızca iPhone'da yayınlanıyor.

| # | Adım | Kim | Süre |
|---|------|-----|------|
| 1 | Apple Developer Program üyeliği | Geliştirici | 1–2 gün (bazen 1 hafta) |
| 2 | Gizlilik politikasını internete koy | Geliştirici + Claude | 1 saat |
| 3 | Xcode'da imzalama, ilk TestFlight sürümü | Claude (geliştiricinin Mac'inde) | 1 saat |
| 4 | Gerçek iPhone'da deneme (aşağıdaki liste) | Geliştirici | 1–3 gün |
| 5 | App Store Connect: sayfa, gizlilik etiketi, yaş sınırı | Geliştirici (metinler hazır) | 1 saat |
| 6 | İncelemeye gönder | Geliştirici | genelde 1–2 gün |

App Store'da zorunlu bir kapalı test süresi yok.

## 1. Üyelik

- developer.apple.com/programs → **Enroll**. En kolayı iPhone'daki **Apple Developer** uygulamasından başvurmak (kimlik fotoğrafıyla doğrulama).
- **Bireysel** (Individual) üyelik yeterli; şirket (D-U-N-S) gerekmez. Mağazada satıcı adı olarak gerçek ad soyad görünür.
- Ücret yıllık (99 $ ya da Türkiye fiyatı). Yenilenmezse uygulama mağazadan kalkar.

## 2. Gizlilik politikası

App Store herkese açık bir URL ister. Metin: `docs/gizlilik.md`, adresi: https://github.com/DenizGoksu/damper/blob/main/docs/gizlilik.md (Destek URL'si: https://github.com/DenizGoksu/damper/issues).
- Google Sites ya da benzeri ücretsiz bir sayfaya yapıştırmak yeterli. GitHub reposu açılınca GitHub Pages'e taşınabilir.
- Sayfada iletişim için bir e-posta adresi olsun (metinde şu an "GitHub Issues" yazıyor; repo açılmadıysa e-posta ile değiştir).

## 3. Xcode ve TestFlight

- `ios/project.yml` içinde `DEVELOPMENT_TEAM` alanına takım kimliğini yaz, `cd ios && xcodegen`.
- Üç paket kimliği otomatik imzalamayla oluşur: `com.denizgoksu.damper`, `.MessageFilter`, `.Report`.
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
- [ ] Bahis mesajı ("500 TL deneme bonusu! Giriş: ornekbet123.com") **Gereksiz**'e düşüyor, bildirim gelmiyor.
- [ ] Sahte kargo ("Gönderiniz teslim edilemedi… turkiye.gov.tr-teslimat.com") **Gereksiz**'e düşüyor.
- [ ] Normal kargo/banka mesajı **İşlemler**'e, mağaza reklamı **Promosyonlar**'a gidiyor; bildirimleri geliyor.
- [ ] Kurallarım'a "bet" ekleyince, içinde "bet" geçen yeni mesaj Gereksiz'e gidiyor (filtre listeyi okuyabiliyor mu).
- [ ] Gereksiz'deki bir mesajda **Gereksiz olarak bildir** / Gereksiz'deki olmayan bir mesajda bildir: Damper ekranı açılıyor.
- [ ] O ekranda seçilen gönderen/kelime, uygulamaya dönünce Kurallarım'da görünüyor. **Belirsiz:** Apple bu eklentinin ortak klasöre yazmasına izin vermeyebilir; yazamıyorsa ekrandaki metni "Kurallarım'a eklenir" yerine buna göre değiştir.
- [ ] Rehberdeki birinin mesajı hiç etkilenmiyor.

## 5. App Store Connect

**Uygulama oluştur:** Ad `Damper: SMS Filtresi` (alınmışsa `Damper - SMS Filtresi`), birincil dil Türkçe, paket `com.denizgoksu.damper`, SKU `damper-ios`.

**Mağaza sayfası** (metinler `docs/magaza.md` › App Store):
- Alt başlık, tanıtım metni, açıklama, anahtar kelimeler.
- Kategori: Utilities (Araçlar). İkincil: yok.
- Ekran görüntüleri, 6,9 inç (1320×2868): `docs/appstore-gorseller/1-gereksiz.png` … `4-kurallar.png`. Apple küçük ekranlar için bunları kendisi küçültür.
  - Yeniden üretmek için: `python3 docs/appstore-gorseller/uret.py`
- Destek URL'si: gizlilik politikası sayfası ya da iletişim sayfası.
- Fiyat: Ücretsiz. Ülkeler: Türkiye (istersen tümü).

**Gizlilik etiketi (App Privacy):** **Data Not Collected.**
- Uygulama internete yalnızca herkese açık kelime listesini GitHub'dan indirmek için bağlanıyor (günde en fazla bir kez, hiçbir bilgi göndermeden). Mesajlar telefonda kontrol ediliyor. Bildirim sunucusu (`Config.apiBase`) yayın sürümünde kapalı.
- Bildirim sunucusu ya da liste güncellemesi ileride açılırsa etiket güncellenmeli: *User Content › Other User Content*, Not Linked to You, tracking yok, amaç App Functionality.

**Yaş sınırı anketi:** Kumar (gerçek para) ve simüle kumar: **Yok**. Uygulama kumar içermiyor; kumar reklamlarını tanıyıp engelliyor. Diğer sorular: Yok. Kullanıcılar arası iletişim: Hayır. Web erişimi: Hayır.

**Şifreleme (Export Compliance):** `ITSAppUsesNonExemptEncryption = false` zaten ayarlı; soru sorulmaz.

**İnceleme notu (App Review Information › Notes, İngilizce):**

> Damper is an SMS filter for users in Turkey. It sorts SMS from unknown senders using Apple's Message Filter extension (ILMessageFilterExtension): illegal gambling ads and fraud messages go to Junk; legitimate transactional messages (deliveries, banks, OTP codes) to Transactions; normal store ads to Promotions. Classification runs entirely on the device (keyword rules plus a small bundled model); the filter extension has no network access. The app's only network request is downloading the public keyword list (rules.json) from the app's open-source GitHub repository at most once a day; nothing is uploaded. No account, ads, analytics or in-app purchases.
>
> How to test: Settings › Apps › Messages › Unknown & Spam › SMS Filtering › Damper. Because test SMS are hard to send to a review device, the app's "Dene" (Try) tab runs the exact same classifier: paste e.g. "500 TL deneme bonusu hesabinda! Giris: ornekbet123.com" to see it routed to Junk, or "Yurtici Kargo: 123456789012 numarali gonderiniz dagitima cikti." to see it routed to Transactions. The app also includes an SMS reporting extension (ILClassificationUIExtension) that appears when the user reports a message as junk/not junk in Messages; it only lets the user add the sender or words to their own local block/allow list. Nothing is sent off the device.

**Demo hesabı:** gerekmiyor (giriş yok).

## Bilinen sınırlar

- Apple yalnızca rehberde kayıtlı olmayan göndericilerin mesajlarını filtreye gösterir; iMessage'lara filtre uygulanmaz.
- Filtre bir mesajı yalnızca klasöre yönlendirebilir; silemez.
- İşlemler/Promosyonlar klasörleri Mesajlar'da sol üstteki Filtreler menüsünde görünür.
