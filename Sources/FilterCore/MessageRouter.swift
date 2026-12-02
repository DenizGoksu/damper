import Foundation

/// Bir SMS'in iPhone'da Mesajlar uygulamasında nereye gideceği.
/// Hem mesaj filtresi eklentisi hem uygulamadaki "Dene" ekranı bunu kullanır; ikisi hep aynı kararı verir.
public enum MessageDestination: Equatable {
    /// Filtreler › İstenmeyen (bildirim gelmez)
    case junk
    case transactions(TransactionKind)
    case promotions
    /// Normal gelen kutusu
    case inbox
}

public struct MessageRouter {
    public let filter: SpamFilter
    public let kinds: MessageKindClassifier?
    /// İşlemler / Promosyon klasörlerine ayır. Kapalıyken spam olmayan her şey gelen kutusuna gider.
    public let sortFolders: Bool
    /// Saldırı modu: spam bombardımanında, "hep geçir" listesi ve kod/kargo/banka gibi işlem mesajları
    /// dışındaki her şey İstenmeyen'e gider.
    public let attackMode: Bool

    public init(filter: SpamFilter, kinds: MessageKindClassifier?, sortFolders: Bool = true, attackMode: Bool = false) {
        self.filter = filter
        self.kinds = kinds
        self.sortFolders = sortFolders
        self.attackMode = attackMode
    }

    /// Ayarlardaki kurallarla: RuleStore'daki kelimeler, sıkı mod, akıllı filtre, klasöre ayırma ve saldırı modu.
    public init(store: RuleStore, now: Date = Date()) throws {
        let attack = store.isAttackModeActive(at: now)
        try self.init(filter: store.makeFilter(),
                      kinds: (store.sortFolders || attack) ? try? MessageKindClassifier() : nil,
                      sortFolders: store.sortFolders,
                      attackMode: attack)
    }

    public func route(_ body: String, sender: String?) -> (MessageDestination, Verdict) {
        let verdict = filter.evaluate(body, sender: sender)
        if verdict.isSpam { return (.junk, verdict) }
        let kind = kinds?.classify(body) ?? .none
        if attackMode, !verdict.allowed {
            // İşlem mesajları (doğrulama kodu, kargo, banka) saldırı sırasında da kaçırılmasın.
            guard case .transaction(let k) = kind else {
                return (.junk, Verdict(isSpam: true, score: verdict.score, category: "saldiri",
                                       reasons: verdict.reasons + ["saldırı modu açık"], smart: verdict.smart))
            }
            return (sortFolders ? .transactions(k) : .inbox, verdict)
        }
        guard sortFolders else { return (.inbox, verdict) }
        switch kind {
        case .none: return (.inbox, verdict)
        case .promotion: return (.promotions, verdict)
        case .transaction(let k): return (.transactions(k), verdict)
        }
    }
}

public extension TransactionKind {
    var label: String {
        switch self {
        case .orders: return "Kargo / sipariş"
        case .finance: return "Banka / ödeme"
        case .reminders: return "Randevu / bilet"
        case .health: return "Sağlık"
        case .publicServices: return "Resmi kurum"
        case .carrier: return "Operatör"
        case .others: return "Kod / güvenlik"
        }
    }
}
