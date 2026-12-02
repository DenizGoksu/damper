import Foundation
import FilterCore

// Akıllı filtre eğitimi: swift run egit
// training/veri.tsv → Sources/FilterCore/Resources/model.json (+ model_kontrol.json, modelin değişmediğini kontrol eden test için)
// Çok sınıflı lojistik regresyon (softmax), SGD. Sonra ağırlıklar 8 bite sıkıştırılır.

let classes = ["normal", "bahis", "dolandiricilik", "kredi", "yatirim", "is"]
let buckets = 4096
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)

func load(_ path: String) -> [(Int, [Int], String)] {
    let text = try! String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    return text.split(separator: "\n").compactMap { line in
        let parts = line.split(separator: "\t", maxSplits: 1).map(String.init)
        guard parts.count == 2, let y = classes.firstIndex(of: parts[0]) else { return nil }
        let n = Normalizer.normalize(parts[1])
        return (y, SmartModel.featureHashes(plain: n.plain, hosts: SpamFilter.linkHosts(in: n.urlSource), buckets: buckets), parts[1])
    }
}

var data = load("training/veri.tsv")
print("Eğitim örneği: \(data.count)")
var W = [Double](repeating: 0, count: classes.count * buckets)
var B = [Double](repeating: 0, count: classes.count)
var rng = SystemRandomNumberGenerator()
struct Seeded: RandomNumberGenerator { var s: UInt64; mutating func next() -> UInt64 { s = s &* 6364136223846793005 &+ 1442695040888963407; return s } }
var seeded = Seeded(s: 20261110)
_ = rng

func logits(_ x: [Int]) -> [Double] {
    (0..<classes.count).map { c in B[c] + x.reduce(0) { $0 + W[c * buckets + $1] } }
}

// Normal örnekler çoğunlukta; toplam ağırlıkları 1300 örnek kadar olsun ki model normal tarafa kaymasın
let normalCount = data.filter { $0.0 == 0 }.count
let normalWeight = min(1.0, 1300.0 / Double(max(normalCount, 1)))
let epochs = 30
let l2 = 1e-4
for epoch in 0..<epochs {
    data.shuffle(using: &seeded)
    let lr = 0.08 / (1 + Double(epoch) * 0.15)
    var loss = 0.0
    for (y, x, _) in data {
        let z = logits(x)
        let m = z.max()!
        let e = z.map { exp($0 - m) }
        let sum = e.reduce(0, +)
        loss -= log(e[y] / sum)
        for c in 0..<classes.count {
            let g = (e[c] / sum - (c == y ? 1 : 0)) * (y == 0 ? normalWeight : 1)
            B[c] -= lr * g
            for h in x { W[c * buckets + h] -= lr * (g + l2 * W[c * buckets + h]) }
        }
    }
    if epoch % 5 == 4 { print("tur \(epoch + 1): ortalama kayıp \(String(format: "%.4f", loss / Double(data.count)))") }
}

// 8 bite sıkıştır
let maxAbs = W.map(abs).max()!
let scale = maxAbs / 127
let q = W.map { Int8(max(-127, min(127, ($0 / scale).rounded()))) }
let bq = B.map { Int(($0 / scale).rounded()) }
// Puan basamağı: her 0.6 log-odds bir puan; en fazla 8 puan (sınır 10, model tek başına engelleyemez)
let step = max(1, Int((0.6 / scale).rounded()))
let json: [String: Any] = [
    "version": 2, "buckets": buckets, "classes": classes, "scale": scale, "bias": bq,
    "step": step, "maxPoints": 8,
    "weights": Data(q.map { UInt8(bitPattern: $0) }).base64EncodedString(),
]
let out = try! JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
let modelURL = root.appendingPathComponent("Sources/FilterCore/Resources/model.json")
try! out.write(to: modelURL)
print("model.json: \(out.count / 1024) KB, scale \(scale), step \(step)")

// Sınama: eğitimde hiç görülmeyen samples.json
let model = try! JSONDecoder().decode(SmartModel.self, from: out)
let samples = try! JSONSerialization.jsonObject(with: Data(contentsOf: root.appendingPathComponent("Sources/FilterCore/Resources/samples.json"))) as! [String: Any]
func texts(_ key: String) -> [String] {
    if let groups = samples[key] as? [String: [String]] { return groups.keys.sorted().flatMap { groups[$0]! } }
    return samples[key] as! [String]
}
var caught = 0, falseAlarm = 0
var check: [[String: Any]] = []
for t in texts("spam") {
    let p = model.predict(message: t)
    if p.margin > 0 { caught += 1 } else { print("  kaçan spam: \(t.prefix(70))  (fark \(p.margin))") }
    check.append(["text": t, "margin": p.margin, "category": p.category, "points": p.points])
}
for t in texts("legit") {
    let p = model.predict(message: t)
    if p.points > 0 { falseAlarm += 1; print("  puan verilen normal: \(t.prefix(70))  (\(p.category) +\(p.points))") }
    check.append(["text": t, "margin": p.margin, "category": p.category, "points": p.points])
}
print("Sınama (eğitimde görülmedi): spam \(caught)/\(texts("spam").count) yakalandı, normal mesajlardan \(falseAlarm)/\(texts("legit").count) tanesine puan verildi")
try! JSONSerialization.data(withJSONObject: check, options: [.prettyPrinted, .sortedKeys])
    .write(to: root.appendingPathComponent("training/model_kontrol.json"))
