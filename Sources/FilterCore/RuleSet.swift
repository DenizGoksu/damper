import Foundation

/// rules.json'un modeli.
public struct RuleSet: Codable {
    public enum MatchMode: String, Codable, CaseIterable {
        /// Kelime başından eşleşir, Türkçe ekleri tolere eder: "bonus" → "bonusunu".
        case prefix
        /// Kelimenin tam kendisi: "bet" → "bet" (ama "beton" değil).
        case exact
        /// Kelimenin içinde herhangi bir yerde: "bahis" → "marsbahis".
        case contains
    }

    public struct Term: Codable {
        public let text: String
        public let weight: Int
        public let match: MatchMode?
        /// bahis (varsayılan), dolandiricilik, kredi, yatirim…
        public let category: String?

        public init(text: String, weight: Int, match: MatchMode?, category: String? = nil) {
            self.text = text; self.weight = weight; self.match = match; self.category = category
        }
    }

    public struct Pattern: Codable {
        public let name: String
        public let regex: String
        public let weight: Int
        public let category: String?
    }

    /// Kurum taklidi: mesaj bir kurumun (PTT, kargo, banka, e-Devlet…) adını kullanıp
    /// linki o kurumun gerçek adresine gitmiyorsa dolandırıcılık şüphesi.
    public struct Impersonation: Codable {
        public struct Brand: Codable {
            public let name: String
            /// Metinde aranacak adlar ("yurtiçi kargo", "yurtici").
            public let aliases: [String]
            /// Gerçek alan adları; alt alan adları da geçerli sayılır.
            public let domains: [String]
            /// Sahte alan adında geçen kurum adı ("ptt-teslimat.com" → "ptt").
            public let hostHints: [String]?
        }
        /// Kurum adı + yabancı link.
        public let weight: Int
        /// Kurum adı + kısa link (bit.ly vb.): gerçek kurumlar da bazen kullandığı için daha düşük.
        public let shortenerWeight: Int
        /// Alan adında kurum adı geçiyor ama gerçek adresi değil.
        public let lookalikeWeight: Int
        /// Kurum adına yazılmış mesaj normal bir telefon numarasından gelmiş.
        public let phoneSenderWeight: Int
        /// Herhangi bir kurumla eşleşmeyen ama güvenilir sayılan adresler.
        public let trustedDomains: [String]
        public let brands: [Brand]
    }

    public struct HostKeyword: Codable {
        public let text: String
        public let weight: Int
    }

    public struct URLRules: Codable {
        public let shorteners: [String]
        public let shortenerWeight: Int
        public let suspiciousTlds: [String]
        public let tldWeight: Int
        public let hostKeywords: [HostKeyword]
        /// jojobet1045.com gibi harf+rakam ile biten alan adları.
        public let numberedHostWeight: Int
    }

    public struct BetSuffix: Codable {
        public let weight: Int
        public let minLength: Int
        /// "bet" ile biten gerçek Türkçe kelimeler (sohbet, rekabet…).
        public let exceptions: [String]
    }

    public let version: Int
    public let threshold: Int
    public let terms: [Term]
    public let safe: [Term]
    public let patterns: [Pattern]
    public let urls: URLRules
    public let betSuffix: BetSuffix
    /// Eski kural dosyalarında yok; nil ise bu kontrol yapılmaz.
    public let impersonation: Impersonation?

    public static func bundled() throws -> RuleSet {
        guard let url = Bundle.module.url(forResource: "rules", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(RuleSet.self, from: Data(contentsOf: url))
    }
}
