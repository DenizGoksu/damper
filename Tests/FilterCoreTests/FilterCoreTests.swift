import Testing
import Foundation
@testable import FilterCore

// Mesaj örnekleri Sources/FilterCore/Resources/samples.json içinde.
let samples = try! Samples.bundled()
let filter = try! SpamFilter()

@Test(arguments: samples.allSpam)
func spamYakalanir(_ message: String) {
    let v = filter.evaluate(message)
    #expect(v.isSpam, "puan \(v.score): \(v.reasons)")
}

@Test(arguments: samples.legit)
func normalMesajGecer(_ message: String) {
    let v = filter.evaluate(message)
    #expect(!v.isSpam, "puan \(v.score): \(v.reasons)")
}

@Test func paketlenmisKurallarDogrulamadanGecer() throws {
    try RuleValidation.validate(RuleSet.bundled(), samples: samples)
}

@Test func bozukKuralSetiReddedilir() throws {
    // Eşiği 0 yapan bir güncelleme her şeyi engellerdi; doğrulama bunu yakalamalı.
    var json = try String(contentsOf: Bundle.module.url(forResource: "rules", withExtension: "json")!, encoding: .utf8)
    json = json.replacingOccurrences(of: "\"threshold\": 10", with: "\"threshold\": 0")
    let rules = try JSONDecoder().decode(RuleSet.self, from: Data(json.utf8))
    #expect(throws: RuleValidation.Failure.self) { try RuleValidation.validate(rules, samples: samples) }
}

@Test func kullaniciKelimeleri() throws {
    let f = try SpamFilter(rules: .bundled(), blockWords: ["Süper Loto"], allowWords: ["casipop destek"])
    #expect(f.evaluate("SÜPER LOTO'da bu hafta büyük ikramiye!").isSpam)
    #expect(!f.evaluate("Casipop destek ekibi: hesabınız kapatıldı").isSpam)
    #expect(f.evaluate("CASIPOP 1000 TL nakit").isSpam)
}

@Test func normallestirme() {
    #expect(Normalizer.normalize("ÇEVRİMSİZ İSTANBUL").plain == "cevrimsiz istanbul")
    #expect(Normalizer.normalize("B0NU$").leet == "bonus")
    #expect(Normalizer.normalize("b o n u s").plain == "bonus")
    #expect(Normalizer.normalize("5.000TL").plain == "5000 tl")
    #expect(Normalizer.normalize("BEDAAVA").squeezed == "bedava")
    #expect(Normalizer.normalize("𝐁𝐎𝐍𝐔𝐒").plain == "bonus")
    #expect(Normalizer.normalize("iddaa").plain == "iddaa")
}

@Test func bildirimdeKisiselBilgiSilinir() {
    let s = ReportScrubber.scrub("Sayın Ayşe Yılmaz, ali.veli@gmail.com HESABINA 1000 TL! Ara: 0532 123 45 67 / +90 850 555 12 34 TC 12345678901 https://t.ly/casipopsms")
    #expect(!s.contains("Ayşe") && !s.contains("ali.veli") && !s.contains("532") && !s.contains("850 555") && !s.contains("12345678901"), "\(s)")
    #expect(s.contains("1000 TL") && s.contains("t.ly/casipopsms"), "\(s)")
}

@Test func hitaptanSonrakiKucukHarfliKelimelerKalir() {
    #expect(ReportScrubber.scrub("SAYIN Ali, hesabına bonus yüklendi") == "SAYIN [isim], hesabına bonus yüklendi")
    #expect(ReportScrubber.scrub("değerli üyemiz bonusunuz hazır") == "değerli üyemiz bonusunuz hazır")
}

@Test func kategoriler() throws {
    let f = try SpamFilter()
    #expect(f.evaluate("PTT: Adres bilgileriniz eksik, guncellemek icin ptt-teslimat.com").category == "dolandiricilik")
    #expect(f.evaluate("Kara listede olanlara kefilsiz kredi!").category == "kredi")
    #expect(f.evaluate("Deneme bonusu 500 TL, freespin hediye").category == "bahis")
    #expect(f.evaluate("Kargonuz yola çıktı").category == nil)
}

@Test func kurumTaklidiSinirlari() throws {
    let f = try SpamFilter()
    // Gerçek kurum adresi: taklit sayılmaz
    #expect(!f.evaluate("PTT: Gönderiniz teslim edilemedi, şubeden alabilirsiniz. ptt.gov.tr").isSpam)
    // Gerçek marka kısa link kullanırsa tek başına engellenmez
    #expect(!f.evaluate("Trendyol: Siparişin kargoya verildi, takip için bit.ly/abc").isSpam)
    // "gibi" kelimesi Gelir İdaresi (GİB) sanılmaz
    #expect(!f.evaluate("Dün konuştuğumuz gibi linki atıyorum: example.com/dosya").reasons.contains { $0.contains("Gelir") })
    // Kurum adına normal numaradan gelen link ek puan alır
    let msg = "PTT: kargonuz depoda bekliyor, bilgi: ptt-kargo.info"
    let fromName = f.evaluate(msg, sender: "PTT")
    let fromPhone = f.evaluate(msg, sender: "+90 532 111 22 33")
    #expect(fromPhone.score == fromName.score + 4)
    #expect(SpamFilter.isPhoneNumber("05321112233") && !SpamFilter.isPhoneNumber("YURTICI"))
}


@Test func gondericiKurallari() throws {
    let f = try SpamFilter(rules: .bundled(), blockWords: ["BETXYZ", "0850 222"], allowWords: ["TRENDYOL", "0532 111 22 33"])
    let normal = "Merhaba, bu hafta görüşelim mi?"
    #expect(f.evaluate(normal, sender: "BETXYZ").isSpam)
    #expect(f.evaluate(normal, sender: "+90 850 222 11 22").isSpam)
    #expect(!f.evaluate(normal, sender: "+90 850 333 11 22").isSpam)
    #expect(f.evaluate(normal, sender: "BETXYZABC").isSpam)   // önek eşleşmesi: BETXYZABC de durur
    #expect(!f.evaluate("deneme bonusu 500 TL hemen gir", sender: "TRENDYOL").isSpam)
    #expect(!f.evaluate("deneme bonusu 500 TL hemen gir", sender: "05321112233").isSpam)
    #expect(f.evaluate("deneme bonusu 500 TL çevrimsiz hemen gir", sender: "05321112234").isSpam)
}

@Test func numara0850() throws {
    let kapali = try SpamFilter(rules: .bundled())
    let acik = try SpamFilter(rules: .bundled(), block0850: true)
    let m = "Size özel kampanyamızdan yararlanın."
    #expect(!kapali.evaluate(m, sender: "08502221122").isSpam)
    #expect(acik.evaluate(m, sender: "08502221122").isSpam)
    #expect(acik.evaluate(m, sender: "+908502221122").isSpam)
    #expect(!acik.evaluate(m, sender: "+905322221122").isSpam)
    #expect(!acik.evaluate(m, sender: "PTT").isSpam)
}

@Test func sikiMod() throws {
    let f = try SpamFilter(rules: .bundled(), strict: true)
    #expect(f.threshold == 7)
    for m in samples.legit { #expect(!f.evaluate(m).isSpam, "sıkı modda engellendi: \(m)") }
    for m in samples.allSpam { #expect(f.evaluate(m).isSpam) }
}

@Test func numaraBicimleri() {
    #expect(SpamFilter.senderNumber("+90 (850) 222 11 22") == "08502221122")
    #expect(SpamFilter.senderNumber("5322221122") == "05322221122")
    #expect(SpamFilter.senderNumber("PTT") == nil)
    #expect(SpamFilter.numberMatches("850", "08502221122"))
    #expect(SpamFilter.numberMatches("444", "4440444"))
    #expect(!SpamFilter.numberMatches("05322221122", "05322221123"))
}

// MARK: - Kullanıcı kelimesi eşleşme türleri

private func engeller(_ kelime: String, _ mesaj: String) throws -> Bool {
    try SpamFilter(rules: .bundled(), blockWords: [kelime]).evaluate(mesaj).isSpam
}

@Test func kelimeKayitBicimi() {
    #expect(UserWordSpec(stored: "=bet") == UserWordSpec(text: "bet", mode: .exact))
    #expect(UserWordSpec(stored: " *bet ") == UserWordSpec(text: "bet", mode: .contains))
    #expect(UserWordSpec(stored: "bet") == UserWordSpec(text: "bet"))
    #expect(UserWordSpec(text: "bet", mode: .exact).stored == "=bet")
}

@Test func kelimeEslesmeTurleri() throws {
    #expect(try engeller("bet", "Betpark'a hoş geldin"))
    #expect(try engeller("bet", "BET365 giriş"))
    #expect(try !engeller("bet", "Superbet'te bugün"))
    #expect(try engeller("=bet", "en iyi bet burada"))
    #expect(try !engeller("=bet", "Betül Hanım randevunuz yarın"))
    #expect(try !engeller("=bet", "Beton döküldü mü?"))
    #expect(try engeller("*bet", "Superbet'te bugün"))
}

@Test func riskliKelimeUyarisi() {
    #expect(SpamFilter.riskyMatches(for: UserWordSpec(text: "bet"), limit: 10).contains("betül"))
    #expect(SpamFilter.riskyMatches(for: UserWordSpec(text: "bet", mode: .exact)).isEmpty)
    #expect(SpamFilter.riskyMatches(for: UserWordSpec(text: "bet", mode: .contains)).contains("alfabet"))
    #expect(SpamFilter.riskyMatches(for: UserWordSpec(text: "deneme bonusu")).isEmpty)
    #expect(SpamFilter.riskyMatches(for: UserWordSpec(text: "0850")).isEmpty)
}

// MARK: - İşlemler / Promosyonlar

let turOrnekleri: [(String, MessageKind)] = [
    ("Siparişiniz kargoya verildi. Yurtiçi Kargo takip no: 123456789012. Detay: ty.gl/abc B001", .transaction(.orders)),
    ("TRENDYOL: Sepetindeki ürünlerde %50'ye varan indirim! Kaçırma: ty.gl/x1 Ret için RET yaz 3404'e gönder B002", .promotion),
    ("Trendyol'dan 100 TL'lik kupon kazandın! 500 TL ve üzeri alışverişlerde geçerli. ty.gl/kp B002", .promotion),
    ("Getir: Siparişin yola çıktı, kuryemiz 10 dakika içinde kapında!", .transaction(.orders)),
    ("Aras Kargo: 1234567 numaralı gönderiniz şubemize ulaşmıştır.", .transaction(.orders)),
    ("Garanti BBVA: Bonus kartınıza 100 TL bonus hediye! Detay: bonus.com.tr B001", .promotion),
    ("Akbank: 482913 doğrulama kodunuzdur. Kimseyle paylaşmayınız.", .transaction(.others)),
    ("Akbank: 482913 doğrulama kodunuz. Kampanyalarımızı kaçırmayın!", .transaction(.others)),
    ("Turkcell: 10 GB hediye internet paketiniz tanımlandı.", .promotion),
    ("Papara: Hesabınıza 1000 TL yatırıldı.", .transaction(.finance)),
    ("Yemeksepeti: 100 TL indirim kodun hazır! Kod: YEMEK100 Hemen sipariş ver.", .promotion),
    ("Enpara: Hesabınıza 5.000 TL havale geldi.", .transaction(.finance)),
    ("MHRS: Randevunuz 05.11.2026 saat 14:00 olarak oluşturuldu.", .transaction(.health)),
    ("HGS: Hesabınızdaki bakiye 20 TL'nin altına düştü.", .transaction(.finance)),
    ("e-Devlet Kapısı: Şifreniz ile giriş yapıldı. Siz değilseniz şifrenizi değiştiriniz.", .transaction(.publicServices)),
    ("Ziraat Bankası'ndan size özel 100.000 TL'ye varan ihtiyaç kredisi! Ret için ZIRAAT RET yaz 4757'ye gönder", .promotion),
    ("SGK: 2026 Kasım ayı emekli maaşınız hesabınıza yatırılmıştır.", .transaction(.publicServices)),
    ("Midas: THYAO hisse senedi alım emriniz gerçekleşti.", .transaction(.finance)),
    ("Hattınıza 5 GB internet tanımlandı.", .transaction(.carrier)),
    ("Uçuşunuz için check-in açıldı. PNR: ABC123", .transaction(.reminders)),
    ("Merhaba, yarın görüşelim mi?", .none),
]

@Test func islemPromosyonAyrimi() throws {
    let c = try MessageKindClassifier()
    for (mesaj, beklenen) in turOrnekleri {
        #expect(c.classify(mesaj) == beklenen, "\(mesaj)")
    }
}

// MARK: - Akıllı filtre

@Test func akilliFiltreYuklenir() throws {
    let m = try SmartModel.bundled()
    #expect(m.classes.first == "normal")
    #expect(m.maxPoints < (try RuleSet.bundled()).threshold, "model tek başına mesaj engelleyememeli")
}

@Test func akilliFiltreNormalMesajaPuanVermez() throws {
    let m = try SmartModel.bundled()
    for t in samples.legit {
        #expect(m.predict(message: t).points == 0, "\(t)")
    }
}

@Test func akilliFiltreKurallarinKacirdiginiYakalar() throws {
    let rules = try RuleSet.bundled()
    let only = try SpamFilter(rules: rules)
    let smart = try SpamFilter(rules: rules, model: .bundled())
    // Kurallarda olmayan yeni bir site adı ve kalıp: kurallar tek başına sınırın altında kalıyor
    let msg = "Sevgili üyemiz 750 TL hoşgeldin hediyesi hesabına eklendi, slot oyna anında çek: zirvekral.top"
    #expect(smart.evaluate(msg).score > only.evaluate(msg).score)
    #expect(smart.evaluate(msg).smart?.category == "bahis")
}

/// Model yeniden eğitilmeden sonuçlar değişirse bu test yakalar.
@Test func akilliFiltreKontrolDosyasi() throws {
    let m = try SmartModel.bundled()
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../training/model_kontrol.json")
    let rows = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [[String: Any]]
    #expect(rows.count > 50)
    for r in rows {
        let p = m.predict(message: r["text"] as! String)
        #expect(p.margin == r["margin"] as! Int)
        #expect(p.category == r["category"] as! String)
    }
}

// MARK: - Yurt dışı numarası, mesajdan kelime çıkarma

@Test func yurtDisiNumarasi() throws {
    #expect(SpamFilter.isForeignNumber("+44 7700 900123"))
    #expect(SpamFilter.isForeignNumber("0012025550123"))
    #expect(!SpamFilter.isForeignNumber("+90 532 111 22 33"))
    #expect(!SpamFilter.isForeignNumber("05321112233"))
    #expect(!SpamFilter.isForeignNumber("PTT"))
    #expect(!SpamFilter.isForeignNumber("4442552"))
    let f = try SpamFilter(rules: .bundled(), blockForeign: true)
    #expect(f.evaluate("Merhaba nasılsın", sender: "+447700900123").isSpam)
    #expect(!f.evaluate("Merhaba nasılsın", sender: "+905321112233").isSpam)
    // "Hep geçir" listesi her zaman önce gelir
    let g = try SpamFilter(rules: .bundled(), allowWords: ["+447700900123"], blockForeign: true)
    #expect(!g.evaluate("Merhaba", sender: "+447700900123").isSpam)
}

@Test func mesajdanKelimeCikar() throws {
    let f = try SpamFilter(rules: .bundled())
    let bahis = f.blockCandidates("Jojobet'e özel deneme bonusu! Giriş: jojo1234.com")
    #expect(bahis.contains("jojo1234.com"))
    #expect(bahis.contains("jojobet"))
    #expect(f.blockCandidates("Gönderiniz yolda. ptt.gov.tr").isEmpty)
    let slot = f.blockCandidates("750 TL hoşgeldin hediyesi, slot oyna anında çek: zirvekral.top")
    #expect(!slot.contains("slot") && slot.contains("zirvekral.top"))
}

// MARK: - Akıllı filtre linkleri ayırt eder

@Test func akilliFiltreLinkleriAyirir() throws {
    let m = try SmartModel.bundled()
    func p(_ link: String) -> SmartModel.Prediction { m.predict(message: "Siparişiniz kargoya verildi, takip için: \(link)") }
    let legit = ["hizlikargo.com.tr/takip", "turkiye.gov.tr", "https://www.ornekmagaza.com/siparis/123", "e-okul.meb.gov.tr"]
    let bad = ["hizli-kargo-takip.xyz", "ptt.gov.tr-teslim.com", "turkiye.gov.tr.iade-odeme.site", "kargo-teslim2026.top/odeme"]
    for l in legit { #expect(p(l).points == 0, "\(l): \(p(l).margin)") }
    for l in bad { #expect(p(l).margin > 0, "\(l): \(p(l).margin)") }
    let worstLegit = legit.map { p($0).margin }.max()!
    let mildestBad = bad.map { p($0).margin }.min()!
    #expect(mildestBad > worstLegit)
    // Link özellikleri
    let f = SmartModel.linkFeatures(hosts: ["ptt.gov.tr-teslim.com"])
    #expect(f.contains("u:tire") && f.contains("u:gizli") && f.contains("u:tld:com"))
    #expect(SmartModel.linkFeatures(hosts: ["turkiye.gov.tr"]).contains("u:son:gov.tr"))
    #expect(!SmartModel.linkFeatures(hosts: ["turkiye.gov.tr"]).contains("u:gizli"))
    #expect(SmartModel.linkFeatures(hosts: ["bit.ly"]).contains("u:kisa"))
}

// MARK: - Gizlenmiş resmi adres

@Test func gizlenmisResmiAdres() throws {
    #expect(SpamFilter.disguisedOfficialHost(["turkiye.gov.tr-teslimat.com"]) == "turkiye.gov.tr-teslimat.com")
    #expect(SpamFilter.disguisedOfficialHost(["edevlet.gov.tr.iade.site"]) != nil)
    #expect(SpamFilter.disguisedOfficialHost(["magaza.com.tr-online.com"]) != nil)
    #expect(SpamFilter.disguisedOfficialHost(["turkiye.gov.tr", "e-okul.meb.gov.tr", "mngkargo.com.tr", "gov.tr"]) == nil)
    #expect(SpamFilter.disguisedOfficialHost(["ornek.com.trendyol.com"]) == nil)
    // Kurum adı geçmese ve "kargo, gönderiniz" gibi güvenli kelimeler olsa da yakalanır (akıllı filtre kapalıyken bile)
    let f = try SpamFilter(rules: .bundled())
    let v = f.evaluate("Kargo: Gönderiniz adres eksikliği nedeniyle teslim edilemedi. 24 saat içinde güncelleyin: turkiye.gov.tr-teslimat.com")
    #expect(v.isSpam && v.category == "dolandiricilik", "\(v.reasons)")
    #expect(!f.evaluate("MNG Kargo: Paketiniz bugün dağıtıma çıktı. Takip: mngkargo.com.tr").isSpam)
}

// MARK: Saldırı modu

@Test func saldiriModu() throws {
    let normal = try MessageRouter(filter: SpamFilter(), kinds: MessageKindClassifier())
    let attack = try MessageRouter(filter: SpamFilter(rules: .bundled(), allowWords: ["Ayşe"]),
                                   kinds: MessageKindClassifier(), attackMode: true)
    let kisisel = "Selam, yarın akşam müsait misin?"
    let kod = "Dogrulama kodunuz: 482913. Bu kodu kimseyle paylasmayin."
    let kargo = "Yurtici Kargo: 123456789012 numarali gonderiniz dagitima cikti."
    let reklam = "Kis indirimi basladi! Tum urunlerde %50 indirim, kacirma."

    #expect(normal.route(kisisel, sender: "+905551112233").0 == .inbox)
    // Saldırı modunda tanımadığın birinin mesajı da Gereksiz'e
    let (dest, v) = attack.route(kisisel, sender: "+905551112233")
    #expect(dest == .junk)
    #expect(v.category == "saldiri")
    #expect(attack.route(reklam, sender: "MAGAZA").0 == .junk)
    // Kod, kargo gibi işlem mesajları yine geçer
    #expect(attack.route(kod, sender: "BANKA").0 == .transactions(.others))
    if case .transactions = attack.route(kargo, sender: "YURTICI").0 {} else { Issue.record("kargo geçmeli") }
    // "Hep geçir" listesi saldırıda da geçer
    #expect(attack.route("Ayşe ben, yeni numaram bu", sender: "+905559998877").0 == .inbox)
    // Klasörler kapalıyken işlem mesajı gelen kutusuna
    let attackNoFolders = try MessageRouter(filter: SpamFilter(), kinds: MessageKindClassifier(), sortFolders: false, attackMode: true)
    #expect(attackNoFolders.route(kod, sender: "BANKA").0 == .inbox)
    #expect(attackNoFolders.route(kisisel, sender: nil).0 == .junk)
}

@Test func saldiriModuSuresiDolar() {
    let store = RuleStore(appGroup: "test.saldiri.\(UUID().uuidString)")
    let now = Date()
    #expect(!store.isAttackModeActive(at: now))
    store.attackModeUntil = now.addingTimeInterval(3600)
    #expect(store.isAttackModeActive(at: now))
    #expect(!store.isAttackModeActive(at: now.addingTimeInterval(3601)))
    store.attackModeUntil = nil
    #expect(!store.isAttackModeActive(at: now))
}

// MARK: Ek almış site adı, kısa linkin devamı (gerçek mesaj, 2026-12-11)

@Test func ekAlmisSiteAdi() throws {
    let f = try SpamFilter()
    func ek(_ m: String) -> Bool { f.evaluate(m).reasons.contains { $0.contains("ek almış") } }
    for w in ["Aresbetten", "Aresbette", "Xyzbete", "Zirvebetin", "ARESBET'TEN"] {
        let v = f.evaluate("\(w) bedava oyun hakkı kazandın, linke tıkla ödülünü al: t.ly/x7")
        #expect(v.isSpam && v.category == "bahis", "\(w): \(v.reasons)")
    }
    for w in ["sohbetten", "rekabette", "nöbete", "gurbetten", "münasebetiyle", "münasebeti", "kaybetti", "kaybetme",
              "elbette", "diyabetli", "isabetli", "Tibet'te", "tabletten", "hitabetin", "rutubetli", "alfabetik", "Elizabete", "betonu"] {
        #expect(!ek(w), "\(w)")
        #expect(f.evaluate(w).score <= 0, "\(w): \(f.evaluate(w).reasons)")
    }
}

@Test func kisaLinkinDevami() throws {
    let f = try SpamFilter()
    func devam(_ m: String) -> Bool { f.evaluate(m).reasons.contains { $0.contains("kısa linkin") } }
    #expect(devam("https://t.ly/aresgiris") && devam("bit.ly/zeusbet") && devam("cutt. ly/xyzslot"))
    #expect(!devam("bit.ly/3kQ9xYz") && !devam("bit.ly/girisim-fonu") && !devam("bit.ly/anket"))
    // "bet" geçmeyen bir site adı da yakalanır
    #expect(f.evaluate("Zirvekraldan bedava oyun hakki kazandin, hemen linke tikla ve odulunu al. t.ly/zirvegiris").isSpam)
    // Yalnızca kısa giriş linki tek başına engellenmez
    #expect(!f.evaluate("Öğrenci portalı: bit.ly/ogrencigiris").isSpam)
}
