import Foundation

/// FilterCore'dan gelen Türkçe etiketleri (tür adı, kalıp adı) cihaz diline çevirir; çevirisi yoksa olduğu gibi döner.
/// Hem uygulama hem bildirme eklentisi kendi paketindeki Localizable.xcstrings'ten okur.
func loc(_ s: String) -> String {
    Bundle.main.localizedString(forKey: s, value: s, table: nil)
}
