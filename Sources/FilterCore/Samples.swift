import Foundation

/// samples.json: ortak test mesajları (testler ve indirilen listenin doğrulaması aynı dosyayı kullanır).
public struct Samples: Decodable {
    public let spam: [String: [String]]
    public let legit: [String]

    public var allSpam: [String] { spam.keys.sorted().flatMap { spam[$0]! } }

    public static func bundled() throws -> Samples {
        guard let url = Bundle.module.url(forResource: "samples", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(Samples.self, from: Data(contentsOf: url))
    }
}

public enum RuleValidation {
    public struct Failure: Error, CustomStringConvertible {
        public let missedSpam: [String]
        public let blockedLegit: [String]
        public var description: String {
            "kaçan spam: \(missedSpam.count), engellenen normal mesaj: \(blockedLegit.count)"
        }
    }

    /// Yeni bir kural seti ancak tüm normal örnekleri geçirip tüm spam örneklerini yakalarsa kabul edilir.
    /// Böylece hatalı bir güncelleme kimsenin kargo/banka mesajını engelleyemez.
    public static func validate(_ rules: RuleSet, samples: Samples) throws {
        let filter = try SpamFilter(rules: rules)
        // Akıllı filtre açıkken de (sıkı modda bile) hiçbir normal örnek engellenmemeli
        let withModel = try (try? SmartModel.bundled()).map { try SpamFilter(rules: rules, strict: true, model: $0) }
        let blocked = samples.legit.filter { filter.evaluate($0).isSpam || withModel?.evaluate($0).isSpam == true }
        let missed = samples.allSpam.filter { !filter.evaluate($0).isSpam }
        if !blocked.isEmpty || !missed.isEmpty {
            throw Failure(missedSpam: missed, blockedLegit: blocked)
        }
    }
}
