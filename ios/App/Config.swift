import Foundation
import FilterCore

enum Config {
    /// Yasal (İYS'ye kayıtlı) reklam SMS'lerinden çıkmak için vatandaş sayfası.
    static let iysURL = URL(string: "https://www.iys.org.tr")!
    /// Yasa dışı bahis ve kumar sitelerini ihbar sayfası (BTK İnternet Bilgi İhbar Merkezi).
    static let ihbarURL = URL(string: "https://www.ihbarweb.org.tr")!

    /// GitHub reposu açılınca doldurulacak, ör. "DenizGoksu/damper". Boşken liste güncellemesi kapalı.
    static let repo: String? = "DenizGoksu/damper"

    /// Bildirim sunucusu (server/ klasöründeki Cloudflare Worker). Yayına alınınca adresi buraya yazılacak.
    /// Geliştirme sürümünde Mac'te çalışan yerel sunucuya (wrangler dev) bağlanır.
    static var apiBase: URL? {
        #if DEBUG
        return URL(string: "http://localhost:8788")
        #else
        return nil
        #endif
    }

    static var reportsEnabled: Bool { apiBase != nil }

    static var rulesURL: URL? {
        repo.flatMap { URL(string: "https://raw.githubusercontent.com/\($0)/main/Sources/FilterCore/Resources/rules.json") }
    }

    static var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    }

    /// Cihaza özel rastgele kimlik. Kim olduğunu bilmeyiz; sadece aynı kişinin bildirimlerini
    /// tek sayabilmek ve hız sınırı için kullanılır.
    static var installId: String {
        let key = "installId"
        if let id = UserDefaults.standard.string(forKey: key) { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: key)
        return id
    }
}
