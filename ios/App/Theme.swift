import SwiftUI
import UIKit

/// Damper görünümü: koyu lacivert zemin, tek vurgu sinyal amberi.
enum Theme {
    static let ink = Color(hex: 0x0B1424)       // zemin
    static let card = Color(hex: 0x15233A)      // kartlar
    static let raised = Color(hex: 0x1C2C47)    // kart içi öğeler
    static let line = Color(hex: 0x22334F)      // ayırıcılar
    static let amber = Color(hex: 0xFFB020)     // Damper'in sesi: vurgu, butonlar
    static let coral = Color(hex: 0xFF5A4F)     // dolandırıcılık, engellendi
    static let text = Color(hex: 0xE8EDF5)
    static let muted = Color(hex: 0x9FB0C8)

    static let uiInk = UIColor(red: 0x0B / 255, green: 0x14 / 255, blue: 0x24 / 255, alpha: 1)
    static let uiText = UIColor(red: 0xE8 / 255, green: 0xED / 255, blue: 0xF5 / 255, alpha: 1)

    /// Başlık yazı tipi (Bricolage Grotesque, uygulamaya gömülü). Dinamik yazı boyutuna uyar.
    static func display(_ size: CGFloat, bold: Bool = false, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom(bold ? "BricolageGrotesque-48ptBold" : "BricolageGrotesque-48ptExtraBold", size: size, relativeTo: style)
    }

    /// Kategori rengi ve adı (Verdict.category ile aynı anahtarlar).
    static func color(for category: String?) -> Color {
        switch category {
        case "bahis": return amber
        case "dolandiricilik": return coral
        default: return muted
        }
    }

    /// Gezinme ve sekme çubuklarını temaya uydurur; uygulama açılırken bir kez çağrılır.
    static func applyAppearance() {
        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = uiInk
        nav.shadowColor = .clear
        nav.titleTextAttributes = [.foregroundColor: uiText, .font: uiFont(18)]
        nav.largeTitleTextAttributes = [.foregroundColor: uiText, .font: uiFont(34)]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        // Üstteyken saydam: iOS 26'da opak scrollEdge görünümü büyük başlığı gizliyor
        let edge = UINavigationBarAppearance()
        edge.configureWithTransparentBackground()
        edge.titleTextAttributes = nav.titleTextAttributes
        edge.largeTitleTextAttributes = nav.largeTitleTextAttributes
        UINavigationBar.appearance().scrollEdgeAppearance = edge
        UINavigationBar.appearance().tintColor = UIColor(red: 1, green: 0xB0 / 255, blue: 0x20 / 255, alpha: 1)

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = uiInk
        tab.shadowColor = UIColor(red: 0x22 / 255, green: 0x33 / 255, blue: 0x4F / 255, alpha: 1)
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
    }

    private static func uiFont(_ size: CGFloat) -> UIFont {
        let base = UIFont(name: "BricolageGrotesque-48ptExtraBold", size: size) ?? .systemFont(ofSize: size, weight: .heavy)
        return UIFontMetrics.default.scaledFont(for: base)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// Damper logosu ("Kapak"): D harfi biçiminde mesaj balonu, içinde kapanmış damper kapağı.
/// Uygulama simgesiyle aynı çizim (tools/ikon.swift). Balonun ortası boş, zemin görünür.
struct LogoMark: View {
    var size: CGFloat = 44

    var body: some View {
        Canvas { ctx, canvas in
            // Çizim 80x80'lik alanda; işaretin kendisi x 14–68, y 14–71 arasında, onu ortala
            let s = min(canvas.width, canvas.height) / 58
            let t = CGAffineTransform(translationX: canvas.width / 2 - 41 * s, y: canvas.height / 2 - 42.5 * s)
                .scaledBy(x: s, y: s)

            var d = Path()
            d.move(to: CGPoint(x: 14, y: 14)); d.addLine(to: CGPoint(x: 42, y: 14))
            d.addCurve(to: CGPoint(x: 68, y: 38), control1: CGPoint(x: 58, y: 14), control2: CGPoint(x: 68, y: 25))
            d.addCurve(to: CGPoint(x: 42, y: 62), control1: CGPoint(x: 68, y: 51), control2: CGPoint(x: 58, y: 62))
            d.addLine(to: CGPoint(x: 32, y: 62)); d.addLine(to: CGPoint(x: 20, y: 71)); d.addLine(to: CGPoint(x: 20, y: 62))
            d.addLine(to: CGPoint(x: 14, y: 62)); d.closeSubpath()
            d.move(to: CGPoint(x: 26, y: 26)); d.addLine(to: CGPoint(x: 41, y: 26))
            d.addCurve(to: CGPoint(x: 56, y: 38), control1: CGPoint(x: 50, y: 26), control2: CGPoint(x: 56, y: 31))
            d.addCurve(to: CGPoint(x: 41, y: 50), control1: CGPoint(x: 56, y: 45), control2: CGPoint(x: 50, y: 50))
            d.addLine(to: CGPoint(x: 26, y: 50)); d.closeSubpath()
            ctx.fill(d.applying(t), with: .color(Theme.amber), style: FillStyle(eoFill: true))

            var flap = Path()
            flap.move(to: CGPoint(x: 23, y: 48)); flap.addLine(to: CGPoint(x: 59, y: 28))
            ctx.stroke(flap.applying(t), with: .color(Theme.amber), style: StrokeStyle(lineWidth: 5.5 * s, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: 37, y: 34, width: 8, height: 8)).applying(t), with: .color(Theme.amber))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Kart: tasarımdaki yuvarlak köşeli koyu yüzey.
struct NightCard<Content: View>: View {
    var padding: CGFloat = 20
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

/// Küçük, büyük harfli bölüm etiketi ("DEVREDE" gibi).
struct Eyebrow: View {
    private let text: Text
    private let color: Color

    init(text key: LocalizedStringKey, color: Color = Theme.muted) {
        text = Text(key)
        self.color = color
    }

    /// Önceden çevrilmiş ya da çevrilmeyecek metin için.
    init(verbatim string: String, color: Color = Theme.muted) {
        text = Text(verbatim: string)
        self.color = color
    }

    var body: some View {
        text
            .textCase(.uppercase)
            .font(.caption.weight(.semibold))
            .tracking(1.2)
            .foregroundStyle(color)
    }
}

/// Amber dolgulu ana buton.
struct AmberButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Theme.amber.opacity(configuration.isPressed ? 0.8 : 1),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

extension View {
    /// List/Form'u gece zeminine oturtur.
    func nightBackground() -> some View {
        scrollContentBackground(.hidden).background(Theme.ink)
    }
}
