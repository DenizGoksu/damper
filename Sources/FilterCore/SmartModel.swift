import Foundation

/// Telefonda çalışan küçük akıllı filtre: kelime ve harf gruplarından spam türünü tahmin eder.
/// İnternete çıkmaz; model Resources/model.json'da (training/ klasöründeki egit aracıyla üretilir).
/// Hesap tamamen tam sayıyla yapılır; aynı mesaj her cihazda birebir aynı puanı alır.
public struct SmartModel: Decodable {
    public let version: Int
    public let buckets: Int
    /// İlk tür her zaman "normal".
    public let classes: [String]
    /// Ağırlık birimi (log-odds); sadece eminlik yüzdesini göstermek için.
    public let scale: Double
    public let bias: [Int]
    /// Her puan için gereken tam sayı fark.
    public let step: Int
    /// Modelin tek başına ekleyebileceği en yüksek puan.
    public let maxPoints: Int
    private let weights: String
    private var w: [Int8] = []

    enum CodingKeys: String, CodingKey { case version, buckets, classes, scale, bias, step, maxPoints, weights }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decode(Int.self, forKey: .version)
        buckets = try c.decode(Int.self, forKey: .buckets)
        classes = try c.decode([String].self, forKey: .classes)
        scale = try c.decode(Double.self, forKey: .scale)
        bias = try c.decode([Int].self, forKey: .bias)
        step = try c.decode(Int.self, forKey: .step)
        maxPoints = try c.decode(Int.self, forKey: .maxPoints)
        weights = try c.decode(String.self, forKey: .weights)
        guard let data = Data(base64Encoded: weights), data.count == buckets * classes.count,
              bias.count == classes.count, classes.first == "normal", step > 0 else {
            throw DecodingError.dataCorruptedError(forKey: .weights, in: c, debugDescription: "bozuk model")
        }
        w = data.map { Int8(bitPattern: $0) }
    }

    public static func bundled() throws -> SmartModel {
        guard let url = Bundle.module.url(forResource: "model", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode(SmartModel.self, from: Data(contentsOf: url))
    }

    public struct Prediction: Equatable {
        /// En olası spam türü (bahis, dolandiricilik…).
        public let category: String
        /// O türün "normal"e göre tam sayı farkı; > 0 ise spam'e daha yakın.
        public let margin: Int
        /// Kurallara eklenecek puan (0…maxPoints).
        public let points: Int
        /// Gösterim için 0…1 eminlik.
        public let confidence: Double
    }

    /// Ham mesaj metninden tahmin (normalleştirme ve link ayıklama burada yapılır).
    public func predict(message: String) -> Prediction {
        let n = Normalizer.normalize(message)
        return predict(plain: n.plain, hosts: SpamFilter.linkHosts(in: n.urlSource))
    }

    /// - Parameters:
    ///   - plain: Normalizer.normalize(text).plain
    ///   - hosts: Mesajdaki link adresleri (SpamFilter.linkHosts)
    public func predict(plain: String, hosts: [String] = []) -> Prediction {
        var sums = bias
        for h in Self.featureHashes(plain: plain, hosts: hosts, buckets: buckets) {
            for c in 0..<classes.count { sums[c] += Int(w[c * buckets + h]) }
        }
        var best = 1
        for c in 2..<classes.count where sums[c] > sums[best] { best = c }
        let margin = sums[best] - sums[0]
        let points = margin > 0 ? min(margin / step, maxPoints) : 0
        let confidence = 1 / (1 + exp(-Double(margin) * scale))
        return Prediction(category: classes[best], margin: margin, points: points, confidence: confidence)
    }

    // MARK: Özellikler

    /// Kelimeler ("w:"), ardışık kelime çiftleri ("b:") ve kelime içi üçlü harf grupları ("c:").
    /// Sadece rakamdan oluşan kelimeler "#" olur (tutar, kod, takip numarası ayırt edilmesin).
    public static func features(plain: String) -> Set<String> {
        let tokens = plain.split(separator: " ").map { t -> String in
            t.unicodeScalars.allSatisfy { ("0"..."9").contains($0) } ? "#" : String(t)
        }
        var out = Set<String>()
        for (i, t) in tokens.enumerated() {
            out.insert("w:" + t)
            if i + 1 < tokens.count { out.insert("b:" + t + " " + tokens[i + 1]) }
            let s = Array(("<" + t + ">").unicodeScalars)
            if s.count >= 5 {
                for j in 0...(s.count - 3) {
                    var tri = "c:"; tri.unicodeScalars.append(contentsOf: s[j..<(j + 3)]); out.insert(tri)
                }
            }
        }
        return out
    }

    /// Türkiye'deki ikinci düzey uzantılar: "gov.tr", "com.tr" gibi adreslerde asıl ad bundan önceki parçadır.
    static let secondLevel: Set<String> = ["com", "gov", "edu", "org", "net", "k12", "bel", "gen", "av", "web", "tsk", "pol", "biz", "info"]

    /// Linkin kendisine dair özellikler ("u:"): uzantı, kısa link mi, tire/rakam, asıl adın parçaları,
    /// ".gov" ya da ".com.tr" gibi parçaların adresin ortasına gizlenmesi.
    public static func linkFeatures(hosts: [String]) -> Set<String> {
        var out = Set<String>()
        let unique = Array(Set(hosts))
        if unique.count > 1 { out.insert("u:coklu") }
        for host in unique {
            let labels = host.split(separator: ".").map(String.init)
            guard labels.count >= 2 else { continue }
            out.insert("u:link")
            let tld = labels[labels.count - 1]
            out.insert("u:tld:" + tld)
            var mainIndex = labels.count - 2
            if labels.count >= 3, tld.count == 2, secondLevel.contains(labels[labels.count - 2]) {
                out.insert("u:son:" + labels[labels.count - 2] + "." + tld)
                mainIndex = labels.count - 3
            }
            let main = labels[mainIndex]
            if mainIndex > 0 { out.insert("u:alt") }
            // "ptt.gov.tr.kargo-teslim.com": resmi görünen parça adresin sonunda değil
            if labels[..<mainIndex].contains(where: { secondLevel.contains($0) || $0 == "tr" }) { out.insert("u:gizli") }
            if labels.count == 2, main.count <= 5 { out.insert("u:kisa") }
            let dashes = main.filter { $0 == "-" }.count
            if dashes >= 1 { out.insert("u:tire") }
            if dashes >= 2 { out.insert("u:tire2") }
            if main.contains(where: \.isNumber) { out.insert("u:rakam") }
            out.insert(main.count <= 5 ? "u:boy:k" : main.count <= 12 ? "u:boy:o" : "u:boy:u")
            for part in main.split(separator: "-") {
                let letters = String(part.filter { !$0.isNumber })
                if letters.count >= 3 { out.insert("u:ad:" + letters) }
            }
        }
        return out
    }

    /// FNV-1a 32 bit, UTF-8 baytları üzerinde; kova = hash % buckets.
    public static func hash(_ s: String) -> UInt32 {
        var h: UInt32 = 2_166_136_261
        for b in s.utf8 { h = (h ^ UInt32(b)) &* 16_777_619 }
        return h
    }

    public static func featureHashes(plain: String, hosts: [String] = [], buckets: Int) -> [Int] {
        features(plain: plain).union(linkFeatures(hosts: hosts)).map { Int(hash($0) % UInt32(buckets)) }
    }
}
