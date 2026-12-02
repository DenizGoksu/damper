#!/usr/bin/env python3
"""
Akıllı filtre için eğitim verisi üretir: training/veri.tsv (tür<TAB>mesaj).

Mesajlar elle yazılmış kalıplar ve kelime bankalarından rastgele (sabit tohumla) birleştirilir.
Gerçek kullanıcı mesajı içermez. Sources/FilterCore/Resources/samples.json BİLEREK kullanılmaz:
model eğitimde görmediği o örneklerle sınanır (egit aracı sonunda raporlar).

Bahis sitesi adları uydurmadır; amaç modelin "…bet", "…slot" gibi biçimleri ve kalıpları öğrenmesi.
"""
import random

R = random.Random(20261110)
pick = R.choice


def fill(template, banks):
    out = template
    while "{" in out:
        start = out.index("{")
        end = out.index("}", start)
        key = out[start + 1:end]
        out = out[:start] + pick(banks[key]) + out[end + 1:]
    return out


FOLD = str.maketrans("çğıöşüÇĞİÖŞÜ", "cgiosuCGIOSU")


def noise(text):
    """Spam göndericilerin hileleri: emoji, büyük harf, Türkçe karakter atma, harf yerine rakam."""
    if R.random() < 0.2:
        text = text.translate(FOLD)
    r = R.random()
    if r < 0.15:
        text = text.upper()
    elif r < 0.25:
        text = text.replace("o", "0", 2).replace("a", "@", 1)
    if R.random() < 0.3:
        text = pick(["🎰 ", "🔥 ", "💰 ", "⚡ ", "🎁 ", "✅ ", ""]) + text + pick([" 🔥", " 💸", " 🍀", "", ""])
    return text


SITE = ["kralbet", "vipslot", "ganyanbet", "zirvebet", "luxcasino", "royalwin", "megabahis", "starspin",
        "betkral", "casinomaks", "slotzone", "efsanebet", "goldwin", "betkeyf", "ruletvip", "bahiskral",
        "spinpark", "jackpotx", "betsaray", "winmax", "betroyal", "kazanbet", "piyanovip", "asbet"]
NUM = ["100", "250", "500", "750", "1000", "1500", "2000", "5000", "300", "150"]
SHORT = ["bit.ly/x7k2", "t.ly/ab3", "cutt.ly/bnz", "tinyurl.com/y8a", "t.me/vipkanal", "is.gd/qw1", "shorturl.at/ka9"]
TLD = [".com", ".net", ".xyz", ".top", ".vip", ".site", ".bet", ".info"]

bahis_banks = {
    "site": SITE, "n": NUM, "short": SHORT, "tld": TLD,
    "num": ["12", "34", "77", "101", "224", "365", "500", "888", "1923", "2026"],
    "bonus": ["deneme bonusu", "hoşgeldin bonusu", "kayıp bonusu", "yatırım bonusu", "freespin", "free spin",
              "bedava bonus", "çevrimsiz bonus", "yatırımsız bonus", "%100 ilk yatırım bonusu", "nakit iade", "freebet"],
    "game": ["canlı casino", "slot", "rulet", "blackjack", "canlı bahis", "sweet bonanza", "gates of olympus",
             "aviator", "poker", "canlı maç bahsi", "tombala", "batak", "okey turnuvası"],
    "cta": ["hemen katıl", "şimdi üye ol", "kaçırma", "fırsatı yakala", "hemen giriş yap", "linke tıkla",
            "tıkla kazan", "sınırlı süre", "son saatler", "bugüne özel"],
    "access": ["güncel giriş adresimiz", "yeni adresimiz", "giriş linki", "güncel adres", "erişim adresi", "yeni giriş"],
    "money": ["anında çekim", "hızlı para çekme", "7/24 çekim", "limitsiz çekim", "papara ile yatırım", "kripto ile yatırım"],
}
bahis_t = [
    "{bonus} {n} TL! Giriş: https://{site}{num}{tld}",
    "{site} güncel adres: https://www.{site}{num}{tld}/tr {bonus}",
    "{cta}: {site}-giris{tld} {n} TL {bonus}",
    "{site}'te {n} TL {bonus} seni bekliyor! {cta}: {short}",
    "{bonus} {n} TL hesabında! {game} keyfi {site}{tld}",
    "{site} {access}: {site}{num}{tld} {money} ve {bonus}",
    "Üyelere özel {n} freespin! {game} oyna, {money}. {short}",
    "{game} oynayana {n} TL {bonus}. {cta} {site}{tld}",
    "Kayıp yaşadın mı? %30 {bonus} anında hesabında. {site}{num}{tld}",
    "{site} kapandı sanma! {access} {site}{num}{tld} {bonus} devam",
    "VIP üyeliğin onaylandı. {n} TL {bonus} yüklendi, {money}. Giriş: {short}",
    "Maç başlamadan oranlar uçtu! {game} için {n} TL {bonus}. {short}",
    "{bonus} + {n} free spin. Çevrim şartı yok. {site}{tld} {cta}",
    "Sayın üyemiz, {access} değişti: {site}{num}{tld}. {money}.",
    "{n} TL yatır {n} TL kazan! {game} ve {game} {site}'te. {short}",
    "Bugün şanslı günün! {game} masasında {n} TL {bonus}. {cta}",
    "{site} ailesine katıl, ilk yatırımına {bonus}. Telegram: {short}",
    "Canlı maçta yüksek oran, {money}. {site}{tld} {cta}",
    "Kupon yap kazan! Her kupona {n} TL {bonus}. {site}{num}{tld}",
    "Hesabına {n} TL tanımlandı, kullanmak için giriş yap: {short} ({site})",
    "{game} turnuvası başladı, ödül havuzu {n}.000 TL! {cta} {site}{tld}",
    "Yasal olmayan değil, lisanslı casino: {site}. {bonus} {n} TL",
    "Arkadaşını getir {n} TL kazan. {game} oyna, {money}. {short}",
    "%200 {n} TL {bonus}",
    "{bonus} {n} TL",
    "DİKKAT! Değerli üyemiz, {site} olarak hesabınıza {n} TL {bonus} tanımlanmıştır.",
    "Sevgili üyemiz {n} TL {bonus} hesabına eklendi, son gün {cta}",
    "%{n} {bonus} sadece bugün!",
    "Dikkat! Önemli! Hesabına {n} TL nakit yüklendi, kodunu kullan ve oynamaya başla",
    "Aynı site farklı isim! {n} TL nakit hesabında, giriş yap",
    "Gerçek para kazandıran {game}: {n} TL ekstra nakit seni bekliyor",
    "İster {n} TL ister {n} TL! Kodunu gir, {game} oynamaya bas",
    "Lisanslı {game}, yatırım limiti {n} TL, {money}",
    "Her gün {n} TL {bonus}, 30 gün boyunca! {cta}",
    "Ekstra {n} TL nakit! {game} masaları açık",
]

KURUM = ["PTT", "e-Devlet", "Yurtiçi Kargo", "Aras Kargo", "MNG Kargo", "HGS", "Turkcell", "Vodafone",
         "Türk Telekom", "SGK", "Gelir İdaresi", "Ziraat Bankası", "Garanti BBVA", "Akbank", "İş Bankası",
         "Emniyet", "Trafik Müdürlüğü", "TEDAŞ", "İGDAŞ", "Enerjisa", "Hepsiburada", "Trendyol", "Amazon"]
FAKE_HOST = ["ptt-kargo-teslim", "edevlet-iade", "hgs-borc-sorgu", "kargo-adres-guncelle", "sgk-destek-odeme",
             "trafik-ceza-ode", "banka-guvenlik-onay", "iade-basvuru", "turkiye-gov-destek", "fatura-iade-al",
             "kart-aidat-iade", "musteri-dogrulama", "hesap-kilit-ac", "teslimat-takip-tr", "odul-kazandiniz"]
FAKE_LINK = ["ptt.gov.tr-{h}.com", "turkiye.gov.tr.{h}.xyz", "{h}-tr.com", "www.{h}.net/odeme", "https://{h}.top/tr",
             "{h}.com.tr-online.com", "edevlet.{h}.site", "https://www.{h}2026.com/giris", "{h}.info/?id=4821",
             "secure-{h}.online", "{h}.click/odeme", "https://{h}.live"]
dol_banks = {
    "k": KURUM, "h": FAKE_HOST, "fl": FAKE_LINK, "tld": TLD + [".com.tr-online.com", ".info", ".org"], "short": SHORT, "n": NUM,
    "issue": ["adres bilgileriniz eksik", "gümrük vergisi ödenmedi", "ödenmemiş borcunuz bulunmaktadır",
              "hesabınız askıya alındı", "kartınız bloke edildi", "şüpheli giriş tespit edildi",
              "iade hakkınız doğdu", "kimlik doğrulamanız gerekiyor", "ceza tutarınız bulunmaktadır",
              "paketiniz depoda bekliyor", "aidat iadesi onaylandı", "ödül kazandınız",
              "aboneliğiniz sona erecek", "son uyarı: icra işlemi başlatılacak"],
    "act": ["bilgilerinizi güncelleyin", "hemen ödeme yapın", "iade başvurunuzu tamamlayın", "doğrulama yapın",
            "kart bilgilerinizi girin", "24 saat içinde onaylayın", "giriş yaparak kontrol edin",
            "tutarı ödeyin", "teslimat ücretini ödeyin"],
    "hurry": ["24 saat içinde", "bugün", "2 saat içinde", "aksi halde", "son gün", "derhal"],
}
dol_t = [
    "{k}: {issue}. {hurry} {act}: {h}{tld}",
    "Sayın müşterimiz, {issue}. İşlem için: {short}",
    "{k} bilgilendirme: {issue}, {act}. {h}{tld}",
    "{issue}! {hurry} işlem yapmazsanız yasal süreç başlatılacaktır. {h}{tld}",
    "{k}: {n} TL {issue}. {act}: {short}",
    "Değerli vatandaşımız, adınıza {n} TL {issue}. {h}{tld}",
    "{k} gönderiniz teslim edilemedi, {issue}. {act}: {h}{tld}",
    "Hesabınızdan {n} TL çekim talebi alındı. Siz değilseniz {act}: {short}",
    "{k} kampanyası: {n} TL hediye çeki kazandınız! Almak için {act}: {h}{tld}",
    "Merhaba anne, telefonum bozuldu bu yeni numaram. Acil {n} TL lazım, IBAN atıyorum",
    "Kargonuz için {n} TL ek ücret çıktı. {hurry} ödenmezse iade edilecek: {short}",
    "{k} güvenlik: {issue}. Kartınızın kapanmaması için {act}: {h}{tld}",
    "Sizi {k} müşteri hizmetlerinden arıyoruz, gelen kodu bize iletin, {issue}",
    "e-Devlet şifreniz {hurry} sıfırlanacak. Önlemek için: {h}{tld}",
    "Elektrik faturanızda {n} TL fazla ödeme var, iade için {act}: {short}",
    "{k}: Maaşınıza {n} TL fark ödemesi tanımlanmıştır. Almak için {act}: {h}{tld}",
    "{k}: Prim borcunuz nedeniyle {hurry} hesaplarınıza bloke konulacaktır. {act}: {short}",
    "Vergi iadeniz onaylandı, {n} TL hesabınıza aktarılacak. {act}: {h}{tld}",
    "Değerli vatandaşımız, bayram ikramiyeniz {n} TL olarak belirlendi. Başvuru: {h}{tld}",
    "{k}: Adınıza kayıtlı aracın ödenmemiş cezası var, {hurry} ödeyin: {h}{tld}",
    "{k}: {issue}. {act}: {fl}",
    "{k} gönderiniz adreste teslim edilemedi. Yeniden teslimat için: {fl}",
    "Sayın müşterimiz, {issue}. {hurry} {act}: {fl}",
    "{k}: {n} TL iade tutarınız hazır. Almak için {fl}",
    "{k}: {issue}, {act}. {fl}",
]

kredi_banks = {
    "n": ["10.000", "20.000", "50.000", "100.000", "150.000", "250.000"],
    "feat": ["kefilsiz", "teminatsız", "evraksız", "kara listede olana", "sicil affı olmadan", "findeks notuna bakmadan",
             "icralı olana", "SGK kaydı olmayana", "masrafsız", "anında onaylı"],
    "c": ["WhatsApp'tan yazın", "hemen arayın 0544 xxx xx xx", "başvuru: {short}", "bilgi için mesaj atın",
          "dosya masrafı yok", "aynı gün hesabınızda"],
    "short": SHORT,
}
kredi_t = [
    "{feat} {n} TL kredi! {feat}, {c}",
    "Bankalardan red mi aldınız? {feat} {n} TL nakit kredi. {c}",
    "{n} TL ihtiyaç kredisi {feat} veriyoruz. {c}",
    "Kredi notunuz düşük olsa da {n} TL kredi alabilirsiniz, {feat}. {c}",
    "Acil paraya mı ihtiyacınız var? {feat} {n} TL, {c}",
    "Kredi kartı borcu olanlara {feat} borç kapatma kredisi {n} TL. {c}",
    "Özel finans: {feat} ve {feat} {n} TL. Faiz %0.99. {c}",
    "Tüm borçlarınızı tek kalemde kapatıyoruz! {feat}, {c}",
    "Maaşına haciz gelenlere, {feat} borç yapılandırma. {c}",
    "İcra dosyanız mı var? {feat} {n} TL çözüm kredisi. {c}",
    "İcralık ve haczi olanlara {feat} kredi, tüm borçlarınızı kapatıyoruz. {c}",
]

yatirim_banks = {
    "asset": ["kripto", "bitcoin", "altın", "forex", "borsa", "hisse sinyal", "coin", "yapay zeka robotu", "ethereum"],
    "gain": ["günde %10", "haftada %50", "ayda %200", "garantili kazanç", "risksiz getiri", "aylık 30.000 TL",
             "1000 TL ile 15.000 TL", "paranızı 3 katına"],
    "c": ["VIP gruba katıl: {short}", "Telegram kanalımız: {short}", "uzmanımız sizi arayacak",
          "ücretsiz danışmanlık için yazın", "kontenjan sınırlı", "WhatsApp grubu: {short}"],
    "short": SHORT,
}
yatirim_t = [
    "{asset} ile {gain} kazanç! {c}",
    "{gain} {asset} yatırımı, risk yok. {c}",
    "Ünlü yatırımcının {asset} stratejisi: {gain}. {c}",
    "{asset} sinyal grubumuzda üyelerimiz {gain} kazandı. {c}",
    "Sadece 500 TL yatır, {asset} robotu {gain} kazandırsın. {c}",
    "Devlet destekli {asset} projesi: {gain}. {c}",
    "Kaçırma! {asset} yükselişe geçti, {gain}. {c}",
]

is_banks = {
    "job": ["YouTube video beğenme", "evden paketleme", "telefonla anket", "ürün beğenme", "video izleme", "yorum yazma", "online veri girişi",
            "sosyal medya beğeni", "otel puanlama", "kalem montajı"],
    "pay": ["günlük 1.500 TL", "saatlik 500 TL", "haftalık 10.000 TL", "görev başı 150 TL", "ayda 40.000 TL"],
    "c": ["WhatsApp: {short}", "başvuru için yazın", "Telegram: {short}", "ön ödeme ile kayıt", "hemen başla: {short}"],
    "short": SHORT,
}
is_t = [
    "{job} işi, {pay} kazan! Deneyim gerekmez. {c}",
    "Evden çalışarak {pay}. {job} için eleman aranıyor. {c}",
    "Merhaba, {job} için seçildiniz. {pay} ödeme yapılır. {c}",
    "Ek gelir fırsatı: {job}, {pay}. {c}",
    "İK departmanından yazıyorum, {job} pozisyonu için {pay}. {c}",
    "Telefonunla {job} yap, {pay} kazan. {c}",
]

# ---- Normal mesajlar: spam ile aynı kelimeleri (kod, kart, hesap, kazandın, bonus…) içeren ama meşru olanlar ----
FIRMA = ["Trendyol", "Hepsiburada", "Getir", "Yemeksepeti", "Migros", "A101", "BİM", "LC Waikiki", "Boyner",
         "Koton", "Defacto", "Teknosa", "MediaMarkt", "n11", "Amazon", "Çiçeksepeti", "Pegasus", "THY", "Obilet",
         "Marti", "BiTaksi", "Starbucks", "Burger King", "Domino's", "Gratis", "Watsons", "Decathlon", "Mavi"]
BANKA = ["Akbank", "Garanti BBVA", "Yapı Kredi", "İş Bankası", "Ziraat Bankası", "QNB", "Enpara", "Papara",
         "DenizBank", "Halkbank", "VakıfBank", "ING", "TEB", "Kuveyt Türk", "Fibabanka"]
KARGO = ["Yurtiçi Kargo", "Aras Kargo", "MNG Kargo", "PTT", "Sürat Kargo", "HepsiJET", "Trendyol Express", "UPS", "DHL"]
normal_banks = {
    "f": FIRMA, "b": BANKA, "k": KARGO,
    "code": ["482913", "107734", "905521", "336108", "770241", "251190", "6643", "8812"],
    "track": ["123456789012", "RR987654321TR", "4455667788", "TR10293847", "7766554433"],
    "n": ["50", "100", "150", "200", "250", "500", "1.250", "3.000", "12.500"],
    "pct": ["%20", "%30", "%40", "%50", "%15"],
    "day": ["yarın", "bugün", "pazartesi", "15 Kasım", "hafta sonu", "cuma"],
    "hour": ["09:30", "14:00", "16:45", "11:15", "18:00"],
    "iys": ["B001", "B002", "B003", ""],
    "name": ["Ayşe", "Mehmet", "Zeynep", "Can", "Elif", "Burak", "Betül", "Emre", "Selin", "Kerem"],
    "place": ["kafede", "evde", "okulda", "sahilde", "AVM'de", "ofiste"],
}
normal_t = [
    # İşlem
    "{b}: {code} doğrulama kodunuzdur. Kimseyle paylaşmayınız.",
    "{b}: Giriş için tek kullanımlık şifreniz {code}. Bu kodu banka çalışanları dahil kimseyle paylaşmayın.",
    "{f} giriş kodun: {code}. Kodu kimseyle paylaşma.",
    "{b}: Kartınızdan {f} işyerinde {n} TL harcama yapıldı.",
    "{b}: Hesabınıza {n} TL havale geldi.",
    "{b}: Kredi kartı ekstreniz hazır. Son ödeme tarihi {day}. Asgari tutar {n} TL.",
    "{b}: Hesabınıza yeni bir cihazdan giriş yapıldı. Siz değilseniz müşteri hizmetlerini arayınız.",
    "{k}: {track} numaralı gönderiniz dağıtıma çıktı.",
    "{k}: {track} numaralı gönderiniz teslim edildi.",
    "{k}: Gönderiniz şubemize ulaşmıştır. Takip no: {track}",
    "{f}: Siparişin yola çıktı, {day} kapında olacak. {iys}",
    "{f}: {track} numaralı siparişiniz kargoya verildi.",
    "{f}: İade talebin onaylandı, {n} TL kartına yatırılacak.",
    "MHRS: Randevunuz {day} saat {hour} olarak oluşturuldu.",
    "e-Devlet Kapısı: Şifreniz ile giriş yapıldı. Siz değilseniz şifrenizi değiştiriniz.",
    "Turkcell: Faturanızın son ödeme tarihi {day}. Tutar {n} TL.",
    "Vodafone: Hattınıza 10 GB internet paketi tanımlandı.",
    "Türk Telekom: {n} TL tutarındaki faturanız ödendi. Teşekkür ederiz.",
    "SGK: Emekli maaşınız hesabınıza yatırılmıştır.",
    "{f} uçuşunuz için online check-in açıldı. PNR: AB12CD",
    "Sayın velimiz, {day} veli toplantısı saat {hour}'da yapılacaktır.",
    "Diş hekimi randevunuz {day} {hour}. Değişiklik için arayınız.",
    "Siparişin hazırlanıyor, kurye {n} dakika içinde yola çıkacak. {f}",
    "{b}: {n} TL tutarındaki otomatik ödemeniz gerçekleşti.",
    "İGDAŞ: Doğalgaz faturanız {n} TL, son ödeme {day}.",
    # Yasal reklam (İYS'li, RET talimatlı)
    "{f}: Sepetindeki ürünlerde {pct} indirim! Ret için RET yaz 3404'e gönder {iys}",
    "{f}: {n} TL'lik kupon kazandın! {n} TL ve üzeri alışverişte geçerli. {iys}",
    "{f}: Hafta sonuna özel {pct} indirim başladı. {iys}",
    "{b}: Bonus kartınıza {n} TL bonus hediye! Kampanya detayları uygulamada. {iys}",
    "{b}'tan size özel {n} TL'ye varan ihtiyaç kredisi! Ret için RET yaz 4757'ye gönder",
    "Turkcell Salla Kazan'da bugün 5 GB hediye seni bekliyor!",
    "{f}: Üyelere özel indirim kodu: UYE{pct}. Son gün {day}! {iys}",
    "{f} uygulamasında çarkı çevir, hediyeni kap! {iys}",
    "{f}: Puanların {day} sona eriyor, harcamayı unutma. {iys}",
    "{f}: Yeni sezon ürünleri mağazalarda! {iys}",
    "{b}: Maaşını taşı, {n} TL promosyon kazan. Detay için şubelerimizi ziyaret edin. {iys}",
    # Kişisel
    "{name}, {day} {hour}'da {place} buluşalım mı?",
    "Akşam maçı izleyelim mi? Oranlar falan boşver, keyif için :)",
    "Anne ben geldim, kapıyı açar mısın",
    "{name} doğum günün kutlu olsun! Nice mutlu yıllara 🎉",
    "Toplantı {hour}'a alındı, slot ayarladım.",
    "Ekmek almayı unutma, bir de süt",
    "Kargon gelmiş, PTT'den almayı unutma",
    "{name} yarın derse gelecek misin? Ödevi atar mısın",
    "Hesabı ben ödedim, sonra bana {n} TL atarsın",
    "Kodu sana attım, okulun wifi şifresi",
    "Bu akşam okey turnuvası var mahallede, gelir misin?",
    "Abi bet365'in reklamını gördün mü dizide, rezalet",
    "Bonus maaş yattı mı sende? Bende hala yok",
    "Yatırım fonu mu alsam altın mı, ne dersin?",
    "Kazandık! Maçı 2-1 aldık, gol {name}'den",
    "Evden çalışıyorum bugün, öğlen ararım",
    "Kredi kartımı evde unuttum, sende para var mı?",
    "{name} hanım randevunuz {day} saat {hour}. Kuaför Nur",
]

TR = str.maketrans("çğıöşüÇĞİÖŞÜ", "cgiosuCGIOSU")


def slug(name):
    return "".join(ch for ch in name.translate(TR).lower() if ch.isalnum())


GOV = ["turkiye.gov.tr", "mhrs.gov.tr", "ptt.gov.tr", "gib.gov.tr", "sgk.gov.tr", "e-okul.meb.gov.tr",
       "hgs.ptt.gov.tr", "ivd.gib.gov.tr", "osym.gov.tr", "ogrenci.ankara.edu.tr", "ebys.istanbul.edu.tr"]
PATH = ["", "", "/kampanya", "/t/8Kx2", "/takip", "/siparis/482913", "/k/ab12", "/odeme", "/firsat", "/tr/kampanyalar"]
PERSONAL_LINK = ["youtu.be/dQx81aZ", "instagram.com/p/Cx9aB2", "maps.app.goo.gl/Xk2aQ9", "meet.google.com/abc-defg-hij",
                 "docs.google.com/document/d/1aB", "open.spotify.com/track/7Kq", "x.com/haber/status/1823",
                 "wa.me/905321112233", "drive.google.com/file/d/9Qw", "zoom.us/j/8812345"]
link_normal_t = [
    ("{F}: Siparişin kargoya verildi. Takip: {FL} {iys}", "f"),
    ("{F}: Sepetindeki ürünlerde {pct} indirim! {FL} Ret için RET yaz 3404'e gönder {iys}", "f"),
    ("{F}: Hafta sonuna özel {pct} indirim başladı, kaçırma! {FL} {iys}", "f"),
    ("{F}: {n} TL'lik kupon kazandın! Detay: {FL} {iys}", "f"),
    ("{F}: İade talebin onaylandı. Ayrıntılar: {FL}", "f"),
    ("{F}: Yeni sezon ürünleri {FL} adresinde. {iys}", "f"),
    ("{F} siparişini değerlendir, {n} puan kazan: {FL}", "f"),
    ("{F}: Kredi kartı ekstreniz hazır. Ödeme için {FL} veya mobil uygulama.", "b"),
    ("{F}: Size özel {n} TL bonus kampanyası. Detay: {FL} {iys}", "b"),
    ("{F}: Hesabınıza yeni cihazdan giriş yapıldı. Siz değilseniz {FL} adresinden şifrenizi değiştirin.", "b"),
    ("{F}'tan size özel ihtiyaç kredisi! Başvuru: {FL} Ret için RET yaz 4757'ye gönder", "b"),
    ("{F}: {track} numaralı gönderiniz dağıtıma çıktı. Takip: {FL}", "k"),
    ("{F}: Gönderiniz teslim edildi. Değerlendirme: {FL}", "k"),
    ("{F}: {track} numaralı gönderiniz şubede. Teslimat saatini seç: {FL}", "k"),
]
gov_t = [
    "e-Devlet Kapısı: Şifreniz ile giriş yapıldı. Siz değilseniz {G} adresinden şifrenizi değiştiriniz.",
    "MHRS: Randevunuz {day} saat {hour}. İptal için {G}",
    "Sayın velimiz, karne bilgileri {G} üzerinden görüntülenebilir.",
    "Sınav sonucunuz açıklandı: {G}",
    "Vergi borcunuzu {G} adresinden veya bankanızdan ödeyebilirsiniz.",
    "Ders kaydı {day} başlıyor, {G} üzerinden yapılacaktır.",
]
personal_link_t = [
    "{name} şuna bak: {PL}",
    "Konumu atıyorum {PL}",
    "Toplantı linki {PL} saat {hour}",
    "Ödevin dosyası burada {PL}",
    "Bu akşam bunu dinle :) {PL}",
    "{name} {day} {hour}'da buluşalım, yer burası {PL}",
]


def link_normals(count):
    out = set()
    tries = 0
    while len(out) < count and tries < count * 30:
        tries += 1
        r = R.random()
        if r < 0.6:
            tmpl, kind = pick(link_normal_t)
            name = pick({"f": FIRMA, "b": BANKA, "k": KARGO}[kind])
            ext = pick([".com", ".com", ".com.tr"]) if kind != "f" or R.random() < 0.3 else ".com"
            host = slug(name) + ext
            if R.random() < 0.15:
                host = "www." + host
            link = host + pick(PATH)
            if R.random() < 0.2:
                link = "https://" + link
            text = tmpl.replace("{F}", name).replace("{FL}", link)
        elif r < 0.8:
            text = pick(gov_t).replace("{G}", pick(GOV) + pick(["", "", "/giris"]))
        else:
            text = pick(personal_link_t).replace("{PL}", ("https://" if R.random() < 0.3 else "") + pick(PERSONAL_LINK))
        out.add(" ".join(fill(text, normal_banks).split()))
    return out


SUS_TLD = [".xyz", ".top", ".site", ".online", ".click", ".info", ".live", ".net", ".com", ".icu", ".shop"]


def fake_link_for(name):
    """Gerçek bir mesajı kopyalayan dolandırıcının koyduğu link: marka adına tire, ek, garip uzantı, gizli .gov.tr"""
    sl = slug(name)
    r = R.random()
    if r < 0.3:
        host = sl + "-" + pick(["takip", "iade", "destek", "odeme", "tr", "online", "musteri", "teslimat"]) + pick(SUS_TLD)
    elif r < 0.45:
        host = pick([sl + ".com.tr-", "ptt.gov.tr-", "turkiye.gov.tr-", "edevlet.gov.tr-", sl + ".gov.tr-"]) \
            + pick(["guvenlik", "online", "islem", "teslim", "iade", "odeme", "destek"]) + pick([".com", ".net", ".xyz", ".site"])
    elif r < 0.6:
        host = pick(["turkiye.gov.tr", "ptt.gov.tr", sl + ".com"]) + "." + pick(FAKE_HOST) + pick(SUS_TLD)
    elif r < 0.75:
        host = sl + pick(["", "-"]) + pick(["2026", "24", "tr1", "365"]) + pick(SUS_TLD)
    elif r < 0.9:
        host = pick(FAKE_HOST) + pick(SUS_TLD)
    else:
        return pick(SHORT)
    link = host + pick(PATH)
    return ("https://" + link) if R.random() < 0.25 else link


def copied_frauds(count):
    """Birebir normal görünen metin + sahte link: modelin linke bakmayı öğrenmesi için."""
    out = set()
    tries = 0
    while len(out) < count and tries < count * 30:
        tries += 1
        if R.random() < 0.8:
            tmpl, kind = pick(link_normal_t)
            name = pick({"f": FIRMA, "b": BANKA, "k": KARGO}[kind])
            text = tmpl.replace("{F}", name).replace("{FL}", fake_link_for(name))
        else:
            text = pick(gov_t).replace("{G}", fake_link_for(pick(["e-Devlet", "PTT", "SGK", "MHRS"])))
        out.add(" ".join(fill(text, normal_banks).split()))
    return out


GROUPS = [
    ("bahis", bahis_t, bahis_banks, 520, True),
    ("dolandiricilik", dol_t, dol_banks, 420, True),
    ("kredi", kredi_t, kredi_banks, 200, True),
    ("yatirim", yatirim_t, yatirim_banks, 200, True),
    ("is", is_t, is_banks, 180, True),
    ("normal", normal_t, normal_banks, 1300, False),
]


def main():
    rows = set()
    for label, templates, banks, count, spammy in GROUPS:
        made = 0
        tries = 0
        while made < count and tries < count * 20:
            tries += 1
            text = fill(pick(templates), banks)
            text = fill(text, {**banks, "short": SHORT})  # bankalardaki iç içe {short}
            text = " ".join(text.split())
            if spammy:
                text = noise(text)
            if (label, text) not in rows:
                rows.add((label, text))
                made += 1
    for text in link_normals(400):
        rows.add(("normal", text))
    for text in copied_frauds(250):
        rows.add(("dolandiricilik", text))
    with open("training/veri.tsv", "w", encoding="utf-8") as f:
        for label, text in sorted(rows):
            f.write(f"{label}\t{text}\n")
    from collections import Counter
    print(Counter(l for l, _ in rows))


if __name__ == "__main__":
    main()
