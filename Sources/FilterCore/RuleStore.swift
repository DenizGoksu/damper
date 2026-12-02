import Foundation

/// Uygulama ile mesaj filtresi eklentisi arasında paylaşılan ayarlar ve kural seti.
/// Eklenti internete çıkamaz; güncel kuralları uygulama indirip ortak klasöre yazar, eklenti buradan okur.
public final class RuleStore {
    public static let appGroup = "group.com.denizgoksu.damper"

    private let defaults: UserDefaults
    private let directory: URL?

    public init(appGroup: String = RuleStore.appGroup) {
        defaults = UserDefaults(suiteName: appGroup) ?? .standard
        directory = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    }

    private var downloadedRulesURL: URL? { directory?.appendingPathComponent("rules.json") }

    // MARK: Kullanıcı kelimeleri

    /// İçinde geçen her mesaj engellenir.
    public var blockWords: [String] {
        get { defaults.stringArray(forKey: "blockWords") ?? [] }
        set { defaults.set(newValue, forKey: "blockWords") }
    }

    /// İçinde geçen mesaj asla engellenmez (ör. bir mağaza ya da kargo firmasının adı).
    public var allowWords: [String] {
        get { defaults.stringArray(forKey: "allowWords") ?? [] }
        set { defaults.set(newValue, forKey: "allowWords") }
    }

    // MARK: Kural seti

    /// İndirilmiş ve doğrulanmış kural seti varsa onu, yoksa uygulamayla gelen seti döndürür.
    public func currentRules() throws -> RuleSet {
        if let url = downloadedRulesURL, let data = try? Data(contentsOf: url),
           let rules = try? JSONDecoder().decode(RuleSet.self, from: data) {
            let bundled = try RuleSet.bundled()
            if rules.version >= bundled.version { return rules }
        }
        return try RuleSet.bundled()
    }

    /// Sıkı mod: spam sınırı düşer, daha az spam kaçar.
    public var strictMode: Bool {
        get { defaults.bool(forKey: "strictMode") }
        set { defaults.set(newValue, forKey: "strictMode") }
    }

    /// 0850 ile başlayan numaraları durdur.
    public var block0850: Bool {
        get { defaults.bool(forKey: "block0850") }
        set { defaults.set(newValue, forKey: "block0850") }
    }

    /// Normal mesajları İşlemler / Promosyonlar klasörlerine ayır (varsayılan açık).
    public var sortFolders: Bool {
        get { defaults.object(forKey: "sortFolders") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "sortFolders") }
    }

    /// Türkiye dışındaki numaralardan (+90 olmayan) gelen mesajları durdur.
    public var blockForeign: Bool {
        get { defaults.bool(forKey: "blockForeign") }
        set { defaults.set(newValue, forKey: "blockForeign") }
    }

    /// Akıllı filtre (telefonda çalışan model) açık mı; varsayılan açık.
    public var smartFilter: Bool {
        get { defaults.object(forKey: "smartFilter") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "smartFilter") }
    }

    // MARK: Saldırı modu

    /// Saldırı modunun kapanacağı an; nil ya da geçmişte ise kapalı.
    public var attackModeUntil: Date? {
        get { defaults.object(forKey: "attackModeUntil") as? Date }
        set { defaults.set(newValue, forKey: "attackModeUntil") }
    }

    public func isAttackModeActive(at now: Date = Date()) -> Bool {
        guard let until = attackModeUntil else { return false }
        return until > now
    }

    public func makeFilter() throws -> SpamFilter {
        try SpamFilter(rules: currentRules(), blockWords: blockWords, allowWords: allowWords,
                       strict: strictMode, block0850: block0850, blockForeign: blockForeign, model: smartFilter ? try? SmartModel.bundled() : nil)
    }

    /// İndirilen kural setini doğrular ve kaydeder. Doğrulamadan geçemezse hata fırlatır, eski set kalır.
    @discardableResult
    public func install(rulesData data: Data) throws -> RuleSet {
        guard data.count <= 512 * 1024 else { throw CocoaError(.fileReadTooLarge) }
        let rules = try JSONDecoder().decode(RuleSet.self, from: data)
        try RuleValidation.validate(rules, samples: Samples.bundled())
        guard let url = downloadedRulesURL else { throw CocoaError(.fileWriteNoPermission) }
        try data.write(to: url, options: .atomic)
        defaults.set(Date(), forKey: "rulesUpdatedAt")
        return rules
    }

    public var rulesUpdatedAt: Date? { defaults.object(forKey: "rulesUpdatedAt") as? Date }

    public var rulesVersion: Int { (try? currentRules().version) ?? 0 }
}
