import Foundation

/// Kullanıcının "hep durdur" / "hep geçir" listesine eklediği kelime ve nasıl eşleşeceği.
/// Kayıtta tek bir metin olarak tutulur (eski kayıtlarla uyumlu):
///   "bet"  → kelimenin başı (betpark, bet365; ama Betül de)
///   "=bet" → tam kelime (sadece "bet")
///   "*bet" → kelimenin içinde (superbet, betpark; ama alfabet de)
public struct UserWordSpec: Equatable, Hashable {
    public var text: String
    public var mode: RuleSet.MatchMode

    public init(text: String, mode: RuleSet.MatchMode = .prefix) {
        self.text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        self.mode = mode
    }

    public init(stored: String) {
        let s = stored.trimmingCharacters(in: .whitespacesAndNewlines)
        switch s.first {
        case "=": self.init(text: String(s.dropFirst()), mode: .exact)
        case "*": self.init(text: String(s.dropFirst()), mode: .contains)
        default: self.init(text: s, mode: .prefix)
        }
    }

    public var stored: String {
        switch mode {
        case .exact: return "=" + text
        case .contains: return "*" + text
        case .prefix: return text
        }
    }
}

/// Riskli kelime uyarısı için günlük kelimeler (Resources/common_words.txt).
public enum CommonWords {
    public static let bundled: [String] = {
        guard let url = Bundle.module.url(forResource: "common_words", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return parse(text)
    }()

    public static func parse(_ text: String) -> [String] {
        text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
    }
}
