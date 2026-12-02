import Foundation

/// Spam olmayan bir mesajın türü: iOS'ta İşlemler / Promosyonlar klasörüne ayırmak için.
public enum MessageKind: Equatable {
    /// Ayrılmaz, normal gelen kutusunda kalır (ör. tanımadığın birinin kişisel mesajı).
    case none
    case transaction(TransactionKind)
    case promotion
}

/// iOS'un İşlemler alt klasörleriyle aynı adlar (ILMessageFilterSubAction.transactional…).
public enum TransactionKind: String, Decodable, CaseIterable {
    case orders, finance, reminders, health, publicServices, carrier, others
}

/// Resources/kinds.json.
public struct KindRules: Decodable {
    public struct Group: Decodable {
        public let tur: TransactionKind
        public let kelimeler: [String]
    }
    public let guvenlik: [String]
    public let promosyon: [String]
    public let islem: [Group]

    public static func bundled() throws -> KindRules {
        guard let url = Bundle.module.url(forResource: "kinds", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(KindRules.self, from: Data(contentsOf: url))
    }
}

public struct MessageKindClassifier {
    private typealias Terms = [([String], RuleSet.MatchMode)]
    private let security: Terms
    private let promotion: Terms
    private let groups: [(TransactionKind, Terms)]

    public init(rules: KindRules) {
        func compile(_ words: [String]) -> Terms {
            words.map(UserWordSpec.init(stored:)).map {
                (Normalizer.normalize($0.text).plain.split(separator: " ").map(String.init), $0.mode)
            }.filter { !$0.0.isEmpty }
        }
        security = compile(rules.guvenlik)
        promotion = compile(rules.promosyon)
        groups = rules.islem.map { ($0.tur, compile($0.kelimeler)) }
    }

    public init() throws { self.init(rules: try .bundled()) }

    public func classify(_ text: String) -> MessageKind {
        let view = SpamFilter.View(Normalizer.normalize(text).plain)
        func any(_ terms: Terms) -> Bool { terms.contains { SpamFilter.matches($0.0, $0.1, view) } }
        let group = groups.first { any($0.1) }?.0
        // Kod ve giriş uyarıları kaçırılmasın: içinde "kazan" geçse bile asla Promosyonlar'a gitmez.
        if any(security) { return .transaction(group ?? .others) }
        if any(promotion) { return .promotion }
        if let group { return .transaction(group) }
        return .none
    }
}
