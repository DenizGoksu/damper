import Foundation

/// Spam göndericilerin filtreyi atlatmak için kullandığı hileleri temizlenmiş metin.
public struct NormalizedText: Equatable {
    /// Küçük harf, Türkçe karakterler katlanmış (ç→c, ı→i…), noktalama → boşluk, rakamlar korunur,
    /// rakam-harf sınırı ayrılmış (1000tl → 1000 tl), binlik ayraçlar silinmiş (5.000 → 5000).
    public let plain: String
    /// Leetspeak çözülmüş hali (b0nus → bonus, ca$ino → casino, k0d → kod).
    public let leet: String
    /// Tüm harf tekrarları teke indirilmiş hali (bedaava → bedava, freeespin → frespin).
    public let squeezed: String
    /// Noktalama korunmuş hali; link/alan adı çıkarmak için.
    public let urlSource: String
}

public enum Normalizer {
    /// Latin harflere benzeyen Kiril, Yunan ve "küçük büyük harf" karakterleri.
    static let lookalikes: [Unicode.Scalar: Unicode.Scalar] = {
        let table: [String: String] = [
            // Kiril
            "а": "a", "А": "a", "в": "b", "В": "b", "е": "e", "Е": "e", "ё": "e",
            "к": "k", "К": "k", "м": "m", "М": "m", "н": "h", "Н": "h", "о": "o", "О": "o",
            "р": "p", "Р": "p", "с": "c", "С": "c", "т": "t", "Т": "t", "у": "y", "У": "y",
            "х": "x", "Х": "x", "і": "i", "І": "i", "ј": "j", "Ј": "j", "ѕ": "s", "Ѕ": "s",
            "ԁ": "d", "һ": "h", "ɡ": "g", "ԛ": "q", "ԝ": "w",
            // Yunan
            "α": "a", "Α": "a", "β": "b", "Β": "b", "ε": "e", "Ε": "e", "ζ": "z", "Ζ": "z",
            "η": "n", "Η": "h", "ι": "i", "Ι": "i", "κ": "k", "Κ": "k", "μ": "u", "Μ": "m",
            "ν": "v", "Ν": "n", "ο": "o", "Ο": "o", "ρ": "p", "Ρ": "p", "τ": "t", "Τ": "t",
            "υ": "u", "Υ": "y", "χ": "x", "Χ": "x",
            // Küçük büyük harfler (ʙᴏɴᴜꜱ)
            "ᴀ": "a", "ʙ": "b", "ᴄ": "c", "ᴅ": "d", "ᴇ": "e", "ꜰ": "f", "ɢ": "g", "ʜ": "h",
            "ɪ": "i", "ᴊ": "j", "ᴋ": "k", "ʟ": "l", "ᴍ": "m", "ɴ": "n", "ᴏ": "o", "ᴘ": "p",
            "ʀ": "r", "ꜱ": "s", "ᴛ": "t", "ᴜ": "u", "ᴠ": "v", "ᴡ": "w", "ʏ": "y", "ᴢ": "z",
            // Türkçe
            "ı": "i", "İ": "i",
        ]
        var map: [Unicode.Scalar: Unicode.Scalar] = [:]
        for (k, v) in table { map[k.unicodeScalars.first!] = v.unicodeScalars.first! }
        return map
    }()

    /// Harf yerine kullanılan rakam ve semboller.
    static let leetMap: [Unicode.Scalar: Unicode.Scalar] = [
        "0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t",
        "@": "a", "$": "s", "€": "e",
    ]

    private static let thousands = try! NSRegularExpression(pattern: "(\\d)[.,](\\d{3})(?!\\d)")
    private static let digitLetter = try! NSRegularExpression(pattern: "(?<=\\d)(?=[a-z])|(?<=[a-z])(?=\\d)")

    public static func normalize(_ input: String) -> NormalizedText {
        // 1. NFKC: tam genişlik (ＢＯＮＵＳ), matematik kalın/italik (𝐁𝐎𝐍𝐔𝐒), daire içi harfler → düz harf.
        let nfkc = input.precomposedStringWithCompatibilityMapping

        // 2. Benzer görünen harfler ve emoji kutulu harfler (🅱🅾🅽🆄🆂).
        var mapped = String.UnicodeScalarView()
        for s in nfkc.unicodeScalars {
            if let r = lookalikes[s] {
                mapped.append(r)
            } else if (0x1F170...0x1F189).contains(s.value) || (0x1F130...0x1F149).contains(s.value) {
                let base: UInt32 = s.value >= 0x1F170 ? 0x1F170 : 0x1F130
                mapped.append(Unicode.Scalar(0x61 + s.value - base)!)
            } else {
                mapped.append(s)
            }
        }

        // 3. Türkçe küçük harf, ı→i, aksanları kaldır (ç→c, ş→s, ğ→g, ö→o, ü→u).
        var folded = String(mapped).lowercased(with: Locale(identifier: "tr_TR"))
        folded = folded.replacingOccurrences(of: "ı", with: "i")
        folded = folded.folding(options: [.diacriticInsensitive, .widthInsensitive], locale: nil)
        folded = folded
            .replacingOccurrences(of: "₺", with: " tl ")
            .replacingOccurrences(of: "%", with: " yuzde ")

        let visible = String(String.UnicodeScalarView(folded.unicodeScalars.filter { !isInvisible($0) }))
        let urlSource = visible.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")

        // 4. Binlik ayraç: 10.000 → 10000 (tutar kalıpları için).
        let noThousands = replace(thousands, in: folded, with: "$1$2")

        let plainRaw = replace(digitLetter, in: clean(noThousands, leet: false), with: " ")
        let plain = postprocess(plainRaw, squeeze: false)
        return NormalizedText(
            plain: plain,
            leet: postprocess(clean(noThousands, leet: true), squeeze: false),
            squeezed: postprocess(plainRaw, squeeze: true),
            urlSource: urlSource
        )
    }

    /// Kural metinlerini de aynı şekilde normalleştirmek için (kurallar Türkçe karakterle yazılabilir).
    static func squeeze(_ s: String) -> String { postprocess(s, squeeze: true) }

    private static func replace(_ re: NSRegularExpression, in s: String, with template: String) -> String {
        re.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: template)
    }

    private static func isInvisible(_ s: Unicode.Scalar) -> Bool {
        switch s.properties.generalCategory {
        case .format, .nonspacingMark, .enclosingMark: return true
        default: return false
        }
    }

    /// Harf ve rakamları tutar; noktalamayı boşluğa çevirir; emoji, sembol ve görünmez karakterleri siler.
    private static func clean(_ s: String, leet: Bool) -> String {
        var out = String.UnicodeScalarView()
        for original in s.unicodeScalars {
            let c = leet ? (leetMap[original] ?? original) : original
            let p = c.properties
            if p.isWhitespace { out.append(" "); continue }
            switch p.generalCategory {
            case .lowercaseLetter, .uppercaseLetter, .titlecaseLetter, .otherLetter, .modifierLetter, .decimalNumber:
                out.append(c)
            case .nonspacingMark, .spacingMark, .enclosingMark, .format,
                 .mathSymbol, .currencySymbol, .modifierSymbol, .otherSymbol, .surrogate, .privateUse:
                continue // emoji ve süslemeler: kelimeyi bölmeden sil (deneme🎁bonusu → denemebonusu)
            default:
                out.append(" ") // noktalama, kontrol karakterleri
            }
        }
        return String(out)
    }

    /// Harf tekrarlarını kısaltır ve aralıklı yazımı birleştirir (b o n u s → bonus).
    /// squeeze=false: 3+ tekrar → 2 (iddaa korunur). squeeze=true: her tekrar → 1 (bedaava → bedava).
    private static func postprocess(_ s: String, squeeze: Bool) -> String {
        let tokens = s.split(separator: " ").map { collapseRepeats(String($0), max: squeeze ? 1 : 2) }
        var result: [String] = []
        var run: [String] = []
        func flush() {
            if run.count >= 3 { result.append(run.joined()) } else { result.append(contentsOf: run) }
            run.removeAll()
        }
        for t in tokens {
            if t.count == 1, t.first!.isLetter { run.append(t) } else { flush(); result.append(t) }
        }
        flush()
        return result.joined(separator: " ")
    }

    private static func collapseRepeats(_ s: String, max: Int) -> String {
        var out = ""
        var last: Character?
        var count = 0
        for ch in s {
            if ch == last { count += 1 } else { last = ch; count = 1 }
            if count <= max || ch.isNumber { out.append(ch) }
        }
        return out
    }
}
