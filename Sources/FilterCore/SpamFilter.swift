import Foundation

public struct Verdict {
    public let isSpam: Bool
    public let score: Int
    /// Engellenen mesajın türü: bahis, dolandiricilik, kredi, yatirim… (engellenmediyse nil)
    public let category: String?
    /// Hangi kuralların puan verdiği; hata ayıklama ve uygulamada "neden engellendi" ekranı için.
    public let reasons: [String]
    /// Akıllı filtrenin tahmini (model yüklüyse).
    public var smart: SmartModel.Prediction? = nil
    /// Kullanıcının "hep geçir" listesine takıldı (saldırı modunda bile geçer).
    public var allowed = false
}

public struct SpamFilter {
    /// Akıllı filtre; nil ise sadece kurallar.
    private let model: SmartModel?
    private struct CompiledTerm {
        let label: String
        let tokens: [String]
        let squeezedTokens: [String]
        let weight: Int
        let mode: RuleSet.MatchMode
        let category: String
    }

    struct View {
        let tokens: [String]
        let compact: String
        init(_ text: String) {
            tokens = text.split(separator: " ").map(String.init)
            compact = tokens.joined()
        }
    }

    public let threshold: Int
    private let rules: RuleSet
    private let terms: [CompiledTerm]
    private let safe: [CompiledTerm]
    private let patterns: [(name: String, regex: NSRegularExpression, weight: Int, category: String)]
    private let brands: [(brand: RuleSet.Impersonation.Brand, aliases: [CompiledTerm])]
    private let blockWords: [UserWord]
    private let allowWords: [UserWord]
    private let block0850: Bool
    private let blockForeign: Bool

    /// Kullanıcı kelimesi. Numara gibi yazıldıysa ("0850", "0532 123 45 67") gönderici numarasıyla da karşılaştırılır.
    private struct UserWord {
        let term: CompiledTerm
        let digits: String?
    }

    /// Sıkı modda spam sınırı bu kadar düşer (10 → 7). Örnek normal mesajların en yükseği 5 puan.
    public static let strictOffset = 3

    private static let hostRegex = try! NSRegularExpression(
        pattern: "(?:https?://)?((?:[a-z0-9-]+\\.)+[a-z]{2,})(?:/[^\\s]*)?")

    /// Kalıplar ve terimler arasında bu kadar karakterden kısa olanlar boşluksuz eşleşmede kullanılmaz
    /// ("onwin" ⊂ "on windows" gibi yanlış eşleşmeleri önlemek için).
    private static let minCompactLength = 8

    /// - Parameters:
    ///   - blockWords: Kullanıcının eklediği kelimeler; geçen mesaj doğrudan engellenir.
    ///   - allowWords: Kullanıcının izin verdiği kelimeler; geçen mesaj asla engellenmez.
    ///     İki listedeki kelimeler hem mesaj metninde hem gönderici adında / numarasında aranır.
    ///   - strict: Sıkı mod; spam sınırı `strictOffset` kadar düşer.
    ///   - block0850: 0850 ile başlayan numaralardan gelen mesajları durdur.
    public init(rules: RuleSet, blockWords: [String] = [], allowWords: [String] = [],
                strict: Bool = false, block0850: Bool = false, blockForeign: Bool = false,
                model: SmartModel? = nil) throws {
        self.rules = rules
        self.model = model
        threshold = strict ? rules.threshold - Self.strictOffset : rules.threshold
        self.block0850 = block0850
        self.blockForeign = blockForeign
        terms = rules.terms.map(Self.compile)
        safe = rules.safe.map(Self.compile)
        patterns = try rules.patterns.map {
            ($0.name, try NSRegularExpression(pattern: $0.regex), $0.weight, $0.category ?? "bahis")
        }
        brands = (rules.impersonation?.brands ?? []).map { b in
            // "gib" → "gibi" gibi yanlış eşleşmeler olmasın: kısa adlar tam kelime olarak aranır
            (b, b.aliases.map { Self.compile(RuleSet.Term(text: $0, weight: 0, match: $0.count <= 4 ? .exact : .prefix)) })
        }
        func userTerms(_ words: [String]) -> [UserWord] {
            words.map { UserWordSpec(stored: $0) }.map {
                UserWord(term: Self.compile(RuleSet.Term(text: $0.text, weight: rules.threshold, match: $0.mode, category: "kullanici")),
                         digits: Self.numberWord($0.text))
            }
            .filter { !$0.term.tokens.isEmpty }
        }
        self.blockWords = userTerms(blockWords)
        self.allowWords = userTerms(allowWords)
    }

    public init() throws { try self.init(rules: .bundled()) }

    private static func compile(_ t: RuleSet.Term) -> CompiledTerm {
        let n = Normalizer.normalize(t.text)
        return CompiledTerm(
            label: t.text,
            tokens: n.plain.split(separator: " ").map(String.init),
            squeezedTokens: n.squeezed.split(separator: " ").map(String.init),
            weight: t.weight,
            mode: t.match ?? .prefix,
            category: t.category ?? "bahis")
    }

    /// - Parameters:
    ///   - sender: Gönderen (numara ya da "PTT" gibi bir ad). Bilinmiyorsa nil.
    public func evaluate(_ message: String, sender: String? = nil) -> Verdict {
        let n = Normalizer.normalize(message)
        let plain = View(n.plain), leet = View(n.leet), squeezed = View(n.squeezed)

        var score = 0
        var reasons: [String] = []
        var byCategory: [String: Int] = [:]
        func add(_ w: Int, _ why: String, _ category: String? = nil) {
            score += w
            if let category, w > 0 { byCategory[category, default: 0] += w }
            reasons.append("\(why) (\(w > 0 ? "+" : "")\(w))")
        }

        func hits(_ t: CompiledTerm) -> Bool {
            Self.matches(t.tokens, t.mode, plain)
                || Self.matches(t.tokens, t.mode, leet)
                || Self.matches(t.squeezedTokens, t.mode, squeezed)
        }

        // Gönderici: "BETXYZ" gibi bir ad ya da numara
        let senderView = sender.map { View(Normalizer.normalize($0).plain) }
        let senderNumber = Self.senderNumber(sender)
        func senderHits(_ w: UserWord) -> Bool {
            if let d = w.digits, let num = senderNumber { return Self.numberMatches(d, num) }
            guard let senderView, senderNumber == nil else { return false }
            return Self.matches(w.term.tokens, w.term.mode, senderView)
        }

        if let allowed = allowWords.first(where: { hits($0.term) || senderHits($0) }) {
            return Verdict(isSpam: false, score: 0, category: nil, reasons: ["izin verdiğin: \(allowed.term.label)"], allowed: true)
        }
        for w in blockWords {
            if senderHits(w) { add(threshold, "engellediğin gönderici: \(w.term.label)", "kullanici") }
            else if hits(w.term) { add(threshold, "engellediğin kelime: \(w.term.label)", "kullanici") }
        }
        if block0850, let num = senderNumber, num.hasPrefix("0850") {
            add(threshold, "0850 numarası", "kullanici")
        }
        if blockForeign, Self.isForeignNumber(sender) {
            add(threshold, "yurt dışı numarası", "kullanici")
        }

        for t in terms where hits(t) { add(t.weight, "kelime: \(t.label)", t.category) }

        let hosts = Self.hosts(in: n.urlSource)
        var impersonating = scoreImpersonation(hosts: hosts, sender: sender, hits: hits, add: add)
        // "turkiye.gov.tr-teslimat.com": resmi uzantı adresin ortasına gizlenmiş. Gerçek mesajda görülmez.
        if let h = Self.disguisedOfficialHost(hosts) {
            add(threshold, "gizlenmiş resmi adres: \(h)", "dolandiricilik")
            impersonating = true
        }
        // Kurum taklidi varsa "kargo", "gönderiniz" gibi güvenli kelimeler mesajı kurtaramaz:
        // sahte kargo mesajları tam olarak bu kelimeleri kullanır.
        if !impersonating {
            for t in safe where hits(t) { add(t.weight, "güvenli: \(t.label)") }
        }

        let range = NSRange(n.plain.startIndex..., in: n.plain)
        for p in patterns where p.regex.firstMatch(in: n.plain, range: range) != nil {
            add(p.weight, "kalıp: \(p.name)", p.category)
        }

        if let word = betSuffixWord(in: plain.tokens + leet.tokens) {
            add(rules.betSuffix.weight, "…bet ile biten: \(word)", "bahis")
        }

        scoreURLs(hosts: hosts, add: add)

        // Akıllı filtre: kurallara en fazla maxPoints ekler; tek başına engelleyemez, şüpheyi kesinleştirir.
        let smart = model?.predict(plain: n.plain, hosts: hosts)
        if let smart, smart.points > 0 {
            add(smart.points, "akıllı filtre: \(smart.category) (%\(Int((smart.confidence * 100).rounded())))", smart.category)
        }

        let isSpam = score >= threshold
        let category = isSpam ? byCategory.max { ($0.value, $1.key) < ($1.value, $0.key) }?.key : nil
        return Verdict(isSpam: isSpam, score: score, category: category, reasons: reasons, smart: smart)
    }

    /// Numara olarak yazılmış kullanıcı kelimesinin rakamları (en az 3 rakam, harf yok); değilse nil.
    public static func numberWord(_ word: String) -> String? {
        let stripped = word.filter { !" +-()".contains($0) }
        guard stripped.count >= 3, stripped.allSatisfy(\.isNumber) else { return nil }
        return canonicalNumber(stripped)
    }

    /// Göndericinin numarası 0'lı yerel biçimde ("0850…", "0532…"); gönderici bir adsa nil.
    static func senderNumber(_ sender: String?) -> String? {
        guard let sender else { return nil }
        let stripped = sender.filter { !" +-()".contains($0) }
        guard stripped.count >= 7, stripped.allSatisfy(\.isNumber) else { return nil }
        return canonicalNumber(stripped)
    }

    /// "+90 850…" / "90850…" / "850…" → "0850…"
    static func canonicalNumber(_ digits: String) -> String {
        if digits.hasPrefix("90"), digits.count == 12 { return "0" + digits.dropFirst(2) }
        if !digits.hasPrefix("0"), digits.count == 10 { return "0" + digits }
        return digits
    }

    /// Kısa yazılan numara ("0850") baştan, uzun yazılan tam numara olarak eşleşir.
    static func numberMatches(_ word: String, _ number: String) -> Bool {
        if word.count >= 10 { return number == word }
        // "850" de "0850" de yazılabilir; "444" gibi sıfırsız numaralar da olduğu için ikisine de bak
        return number.hasPrefix(word) || (!word.hasPrefix("0") && number.hasPrefix("0" + word))
    }

    /// Normal telefon numarası mı ("+90 532…", "0850…"), yoksa "PTT" gibi bir gönderici adı mı?
    /// "+44…", "0044…" gibi Türkiye (+90) dışı bir numara mı? Kısa kodlar ve gönderici adları değildir.
    public static func isForeignNumber(_ sender: String?) -> Bool {
        guard let sender else { return false }
        let s = sender.filter { !" -()".contains($0) }
        let digits: Substring
        if s.hasPrefix("+") { digits = s.dropFirst() }
        else if s.hasPrefix("00") { digits = s.dropFirst(2) }
        else { return false }
        return digits.count >= 8 && digits.allSatisfy(\.isNumber) && !digits.hasPrefix("90")
    }

    /// Spam bir mesajdan engelleme listesine eklenebilecek kelimeler: güvenilir olmayan link adresleri,
    /// bahis sitesi adları ve kalıplar. Normal kelimeleri de yakalayacak olanlar elenir.
    public func blockCandidates(_ message: String, commonWords: [String] = CommonWords.bundled, limit: Int = 4) -> [String] {
        let n = Normalizer.normalize(message)
        let plain = View(n.plain), leet = View(n.leet), squeezed = View(n.squeezed)
        func hits(_ t: CompiledTerm) -> Bool {
            Self.matches(t.tokens, t.mode, plain) || Self.matches(t.tokens, t.mode, leet) || Self.matches(t.squeezedTokens, t.mode, squeezed)
        }
        let trusted = (rules.impersonation?.trustedDomains ?? []) + (rules.impersonation?.brands.flatMap(\.domains) ?? [])
        var found = Self.hosts(in: n.urlSource).filter { h in !trusted.contains { Self.isUnder(h, $0) } }
        found += terms.filter { $0.weight >= 5 && hits($0) }.sorted { $0.weight > $1.weight }.map(\.label)
        if let w = betSuffixWord(in: plain.tokens + leet.tokens) { found.append(w) }
        var seen = Set<String>()
        return found.map { $0.lowercased(with: Locale(identifier: "tr")) }
            .filter { seen.insert($0).inserted }
            .filter { $0.count >= 4 && Self.riskyMatches(for: UserWordSpec(text: $0, mode: .contains), commonWords: commonWords).isEmpty }
            .prefix(limit).map { $0 }
    }

    public static func isPhoneNumber(_ sender: String?) -> Bool {
        guard let sender else { return false }
        let digits = sender.filter { !" +-()".contains($0) }
        return digits.count >= 10 && digits.allSatisfy(\.isNumber)
    }

    private static func isUnder(_ host: String, _ domain: String) -> Bool {
        host == domain || host.hasSuffix("." + domain)
    }

    /// Kurum taklidi puanı. Taklit tespit edildiyse true döner.
    private func scoreImpersonation(
        hosts: [String], sender: String?, hits: (CompiledTerm) -> Bool, add: (Int, String, String?) -> Void
    ) -> Bool {
        guard let cfg = rules.impersonation, !hosts.isEmpty else { return false }
        let mentioned = brands.filter { $0.aliases.contains(where: hits) }.map(\.brand)
        guard let brand = mentioned.first else { return false }

        let trusted = cfg.trustedDomains + cfg.brands.flatMap(\.domains)
        let foreign = hosts.filter { h in !trusted.contains { Self.isUnder(h, $0) } }
        guard let host = foreign.first else { return false }

        let cat = "dolandiricilik"
        if rules.urls.shorteners.contains(where: { Self.isUnder(host, $0) }) {
            add(cfg.shortenerWeight, "\(brand.name) adına kısa link: \(host)", cat)
        } else {
            add(cfg.weight, "\(brand.name) adına başka adres: \(host)", cat)
        }
        let compactForeign = foreign.map { $0.replacingOccurrences(of: "-", with: "") }
        if let b = mentioned.first(where: { b in (b.hostHints ?? []).contains { hint in compactForeign.contains { $0.contains(hint) } } }) {
            add(cfg.lookalikeWeight, "sahte \(b.name) adresi", cat)
        }
        if Self.isPhoneNumber(sender) {
            add(cfg.phoneSenderWeight, "\(brand.name) adına normal numaradan", cat)
        }
        return true
    }

    // MARK: - Eşleştirme

    static func matches(_ term: [String], _ mode: RuleSet.MatchMode, _ view: View) -> Bool {
        guard !term.isEmpty else { return false }
        let compactTerm = term.joined()

        if mode == .contains {
            if term.count == 1, view.tokens.contains(where: { $0.contains(term[0]) }) { return true }
        } else if view.tokens.count >= term.count {
            for i in 0...(view.tokens.count - term.count) {
                var ok = true
                for j in 0..<term.count {
                    let word = view.tokens[i + j]
                    let isLast = j == term.count - 1
                    let hit = (mode == .prefix && isLast) ? word.hasPrefix(term[j]) : word == term[j]
                    if !hit { ok = false; break }
                }
                if ok { return true }
            }
        }
        // Bitişik ya da emojiyle bölünmüş yazım: "denemebonusu", "deneme🎁bonusu"
        if mode != .exact, compactTerm.count >= minCompactLength {
            return view.compact.contains(compactTerm)
        }
        return false
    }

    /// Kullanıcının eklemek istediği kelime, günlük mesajlarda geçen hangi normal kelimeleri de yakalar?
    /// Ör. "bet" (kelimenin başı) → ["betül", "beton", "betimleme"]. Uygulama kelimeyi eklemeden önce uyarır.
    public static func riskyMatches(for spec: UserWordSpec, commonWords: [String] = CommonWords.bundled, limit: Int = 3) -> [String] {
        guard numberWord(spec.text) == nil else { return [] }
        let term = compile(RuleSet.Term(text: spec.text, weight: 0, match: spec.mode, category: "kullanici"))
        guard !term.tokens.isEmpty else { return [] }
        var found: [String] = []
        for word in commonWords where found.count < limit {
            let n = Normalizer.normalize(word)
            if matches(term.tokens, spec.mode, View(n.plain)) || matches(term.squeezedTokens, spec.mode, View(n.squeezed)) {
                found.append(word)
            }
        }
        return found
    }

    private func betSuffixWord(in tokens: [String]) -> String? {
        let cfg = rules.betSuffix
        for token in tokens {
            let letters = String(token.prefix { $0.isLetter })
            guard letters.count == token.count || token.dropFirst(letters.count).allSatisfy(\.isNumber) else { continue }
            guard letters.count >= cfg.minLength, letters.hasSuffix("bet") else { continue }
            if cfg.exceptions.contains(where: { letters.hasSuffix($0) }) { continue }
            return letters
        }
        return nil
    }

    /// "cutt. ly/abc", "t. me /kanal" gibi boşlukla bölünmüş linkleri birleştirir.
    private static let splitLink = try! NSRegularExpression(
        pattern: "([a-z0-9])\\. (ly|me|io|gy|co|com|net|org|link|ac|xyz|vip|site|top)\\b ?(/)?")

    /// Resmi görünen uzantılar ("gov.tr", "com.tr"…) adresin sonunda değil de ortasında geçiyorsa o adres.
    /// Ör. "turkiye.gov.tr-teslimat.com", "edevlet.gov.tr.iade.site".
    public static func disguisedOfficialHost(_ hosts: [String]) -> String? {
        let official = ["gov.tr", "edu.tr", "com.tr", "org.tr", "k12.tr", "bel.tr", "pol.tr", "tsk.tr", "av.tr"]
        return hosts.first { h in
            official.contains { o in
                guard h != o, !h.hasSuffix("." + o) else { return false }
                return h.hasPrefix(o + ".") || h.hasPrefix(o + "-") || h.contains("." + o + ".") || h.contains("." + o + "-")
            }
        }
    }

    /// Mesajdaki link adresleri ("www." atılmış). Akıllı filtre de bunu kullanır.
    public static func linkHosts(in urlSource: String) -> [String] { hosts(in: urlSource) }

    private static func hosts(in raw: String) -> [String] {
        let text = splitLink.stringByReplacingMatches(
            in: raw, range: NSRange(raw.startIndex..., in: raw), withTemplate: "$1.$2$3")
        let range = NSRange(text.startIndex..., in: text)
        return hostRegex.matches(in: text, range: range).compactMap { m in
            guard let r = Range(m.range(at: 1), in: text) else { return nil }
            var h = String(text[r])
            if h.hasPrefix("www.") { h.removeFirst(4) }
            return h
        }
    }

    private func scoreURLs(hosts: [String], add: (Int, String, String?) -> Void) {
        let cfg = rules.urls
        guard !hosts.isEmpty else { return }

        if let h = hosts.first(where: { h in cfg.shorteners.contains { h == $0 || h.hasSuffix("." + $0) } }) {
            add(cfg.shortenerWeight, "kısa link: \(h)", nil)
        }
        if let h = hosts.first(where: { cfg.suspiciousTlds.contains(String($0.split(separator: ".").last!)) }) {
            add(cfg.tldWeight, "şüpheli uzantı: \(h)", nil)
        }

        var usedKeywords = Set<String>()
        for host in hosts {
            let labels = host.split(separator: ".").dropLast().map(String.init) // uzantıyı çıkar
            let leetHost = labels.map { String(String.UnicodeScalarView($0.unicodeScalars.map { Normalizer.leetMap[$0] ?? $0 })) }
            for kw in cfg.hostKeywords where !usedKeywords.contains(kw.text) {
                let hit = (labels + leetHost).contains { label in
                    label.contains(kw.text)
                        && !(kw.text == "bet" && rules.betSuffix.exceptions.contains { label.contains($0) })
                }
                if hit {
                    usedKeywords.insert(kw.text)
                    add(kw.weight, "linkte '\(kw.text)': \(host)", "bahis")
                }
            }
        }

        let numbered = hosts.first { host in
            host.split(separator: ".").contains { label in
                let letters = label.prefix { $0.isLetter }
                let digits = label.dropFirst(letters.count)
                return letters.count >= 4 && (2...5).contains(digits.count) && digits.allSatisfy(\.isNumber)
            }
        }
        if let h = numbered { add(cfg.numberedHostWeight, "numaralı alan adı: \(h)", "bahis") }
    }
}

public extension Verdict {
    /// Kullanıcıya gösterilecek tür adı.
    var categoryLabel: String? { Self.label(for: category) }

    static func label(for category: String?) -> String? {
        switch category {
        case nil: return nil
        case "bahis": return "Bahis / kumar"
        case "dolandiricilik": return "Dolandırıcılık şüphesi"
        case "kredi": return "Yasa dışı kredi"
        case "yatirim": return "Sahte yatırım"
        case "is": return "Sahte iş teklifi"
        case "kullanici": return "Senin kuralın"
        case "saldiri": return "Saldırı modu"
        default: return category
        }
    }
}
