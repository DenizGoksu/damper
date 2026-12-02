import Foundation
import FilterCore

// Kullanım:
//   swift run kontrol "mesaj metni"
//   swift run kontrol --dosya ornekler.txt     (mesajlar arasında "---" satırı)
//   pbpaste | swift run kontrol

let filter = try SpamFilter()
var args = Array(CommandLine.arguments.dropFirst())

var messages: [String]
if args.first == "--dosya", args.count == 2 {
    let text = try String(contentsOfFile: args[1], encoding: .utf8)
    messages = text.components(separatedBy: "\n---\n")
} else if !args.isEmpty {
    messages = [args.joined(separator: " ")]
} else {
    messages = [String(data: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8) ?? ""]
}

var spamCount = 0
for raw in messages {
    let message = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !message.isEmpty else { continue }
    let v = filter.evaluate(message)
    if v.isSpam { spamCount += 1 }
    let preview = message.replacingOccurrences(of: "\n", with: " ").prefix(70)
    print("\(v.isSpam ? "🚫 SPAM " : "✅ TEMİZ") puan \(v.score)/\(filter.threshold)  \(preview)")
    for r in v.reasons { print("      • \(r)") }
}
if messages.count > 1 { print("\nToplam: \(spamCount)/\(messages.count) spam") }
