import Foundation

/// Kullanıcı bir mesajı bildirmeden önce kişisel bilgileri siler.
/// Bahis linkleri ve site adları korunur; kural yazmak için gereken onlar.
public enum ReportScrubber {
    private static let rules: [(NSRegularExpression, String)] = [
        // e-posta
        (#"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#, "[e-posta]"),
        // IBAN
        (#"(?i)\bTR\s?\d{2}(?:\s?\d){22}\b"#, "[iban]"),
        // telefon: +90 5xx xxx xx xx, 05xx…, 0850…
        (#"(?:\+?90[\s-]?)?\(?0?[2-58]\d{2}\)?[\s-]?\d{3}[\s-]?\d{2}[\s-]?\d{2}\b"#, "[telefon]"),
        // TC kimlik no, kart no ve diğer uzun rakam dizileri
        (#"\b\d{9,}\b"#, "[numara]"),
        // hitap + isim: "Sayın Deniz G." → "Sayın [isim]"
        (#"\b((?i:say[ıi]n|sevgili|de[ğg]erli))\s+\p{Lu}[\p{L}.]*(?:\s+\p{Lu}[\p{L}.]*)?"#, "$1 [isim]"),
    ].map { (try! NSRegularExpression(pattern: $0.0), $0.1) }

    public static func scrub(_ text: String) -> String {
        var s = text
        for (re, template) in rules {
            s = re.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: template)
        }
        return s
    }
}
