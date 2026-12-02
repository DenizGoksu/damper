import SwiftUI
import FilterCore

/// Bir mesajı yapıştırıp Damper'in ne karar vereceğini görme ekranı.
struct TryView: View {
    @EnvironmentObject private var model: AppModel
    @State private var text = ""
    @State private var sender = ""
    @FocusState private var focused: Bool

    private var result: (MessageDestination, Verdict)? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let s = sender.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : model.route(t, sender: s.isEmpty ? nil : s)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $text)
                        .frame(minHeight: 140)
                        .focused($focused)
                        .overlay(alignment: .topLeading) {
                            if text.isEmpty {
                                Text("Şüphelendiğin SMS'i buraya yapıştır…")
                                    .foregroundStyle(.tertiary)
                                    .padding(.top, 8).padding(.leading, 5)
                                    .allowsHitTesting(false)
                            }
                        }
                    HStack {
                        PasteButton(payloadType: String.self) { strings in
                            if let s = strings.first { text = s }
                        }
                        .labelStyle(.titleAndIcon)
                        .buttonBorderShape(.capsule)
                        Spacer()
                        if !text.isEmpty {
                            Button("Temizle", role: .destructive) { text = "" }
                        }
                    }
                    TextField("Gönderici (isteğe bağlı): ad ya da numara", text: $sender)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } footer: {
                    Text("Mesajlar'da SMS'e basılı tut › Kopyala, sonra buraya yapıştır. Ne karar vereceğimi ve nedenini gösteririm.")
                        .foregroundStyle(Theme.muted)
                }
                .listRowBackground(Theme.card)

                if let (destination, v) = result {
                    ResultSection(destination: destination, verdict: v, threshold: model.filter?.threshold ?? 10)
                    if v.category == "bahis" {
                        Section {
                            Link(destination: Config.ihbarURL) {
                                Label("Bu bahis sitesini ihbar et", systemImage: "flag")
                            }
                        } footer: {
                            Text("Mesajdaki site adresini ihbarweb.org.tr'ye bildirirsen site erişime kapatılabilir.")
                                .foregroundStyle(Theme.muted)
                        }
                        .listRowBackground(Theme.card)
                    }
                    if Config.reportsEnabled {
                        Section {
                            NavigationLink {
                                ReportView(kind: v.isSpam ? .wronglyBlocked : .missedSpam, text: text)
                            } label: {
                                Label(v.isSpam ? "Bu normal bir mesaj, yanlış durdurdun"
                                               : "Bu bir spam, kaçırdın",
                                      systemImage: "exclamationmark.bubble")
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            }
            .nightBackground()
            .navigationTitle("Dene")
            #if DEBUG
            .onAppear { if text.isEmpty, let t = UserDefaults.standard.string(forKey: "onizlemeMetni") { text = t } }
            #endif
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Bitti") { focused = false }
                }
            }
        }
    }
}

private struct ResultSection: View {
    let destination: MessageDestination
    let verdict: Verdict
    let threshold: Int

    private var accent: Color {
        switch destination {
        case .junk: return Theme.color(for: verdict.category)
        case .inbox: return Theme.amber
        default: return Theme.muted
        }
    }

    private var title: String {
        switch destination {
        case .junk: return String(localized: "Kapakta kalır.")
        case .transactions: return String(localized: "İşlemler'e gider.")
        case .promotions: return String(localized: "Promosyon'a gider.")
        case .inbox: return String(localized: "Geçebilir.")
        }
    }

    private var detail: String {
        switch destination {
        case .junk: return String(localized: "Mesajlar'da Filtreler › İstenmeyen klasörüne gider, bildirim gelmez.")
        case .transactions(let k): return String(localized: "\(loc(k.label)) mesajı. Mesajlar'da Filtreler › İşlemler › \(k.folderName) klasöründe durur, bildirimi gelir.")
        case .promotions: return String(localized: "Normal bir reklam. Engellenmez; Mesajlar'da Filtreler › Promosyon'a ayrılır.")
        case .inbox: return String(localized: "Gelen kutuna normal şekilde düşer.")
        }
    }

    private var eyebrow: String {
        switch destination {
        case .junk: return verdict.categoryLabel.map(loc) ?? "Spam"
        case .transactions: return String(localized: "İşlem")
        case .promotions: return String(localized: "Reklam")
        case .inbox: return String(localized: "Temiz")
        }
    }

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                Eyebrow(verbatim: eyebrow, color: accent)
                Text(title)
                    .font(Theme.display(30, relativeTo: .title))
                    .foregroundStyle(destination == .junk ? accent : Theme.text)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    ScoreBox(title: "Kurallar", value: String(localized: "\(verdict.score) puan"), note: String(localized: "Sınır \(threshold)"))
                    if let smart = verdict.smart {
                        let spammy = smart.margin > 0
                        ScoreBox(title: "Akıllı filtre",
                                 value: spammy ? loc(Verdict.label(for: smart.category) ?? smart.category) : String(localized: "Normal"),
                                 note: nil,
                                 progress: spammy ? smart.confidence : 1 - smart.confidence,
                                 tint: spammy ? Theme.color(for: smart.category) : Theme.amber)
                    }
                }
            }
            .padding(.vertical, 6)
        }
        .listRowBackground(Theme.card)
        let reasons = verdict.reasons.compactMap(friendlyReason)
        if !reasons.isEmpty {
            Section {
                ForEach(reasons, id: \.self) { Text($0).font(.callout) }
            } header: {
                Text("Neden?")
            }
            .listRowBackground(Theme.card)
        }
    }
}

private struct ScoreBox: View {
    let title: LocalizedStringKey
    let value: String
    let note: String?
    var progress: Double? = nil
    var tint: Color = Theme.amber

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(Theme.muted)
            Text(value).font(.headline)
            if let note { Text(note).font(.caption).foregroundStyle(Theme.muted) }
            if let progress { ProgressView(value: progress).tint(tint) }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.ink.opacity(0.6), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Motorun teknik gerekçesini okunur hâle getirir; puan düşürenleri gizler.
func friendlyReason(_ raw: String) -> String? {
    guard let open = raw.range(of: " (", options: .backwards), raw.hasSuffix(")") else { return raw }
    let weightText = raw[open.upperBound..<raw.index(before: raw.endIndex)]
    guard let weight = Int(weightText.replacingOccurrences(of: "+", with: "")) else { return raw }
    guard weight > 0 else { return nil }
    let r = String(raw[..<open.lowerBound])
    func rest(_ prefix: String) -> String? { r.hasPrefix(prefix) ? String(r.dropFirst(prefix.count)) : nil }
    if let x = rest("akıllı filtre: ") {
        let cat = x.components(separatedBy: " (").first ?? ""
        return String(localized: "Akıllı filtre: \(loc(Verdict.label(for: cat) ?? cat))")
    }
    if let x = rest("kelime: ") { return String(localized: "\"\(x)\" ifadesi") }
    if let x = rest("kalıp: ") { let t = loc(x); return t.prefix(1).uppercased() + t.dropFirst() }
    if let x = rest("engellediğin kelime: ") { return String(localized: "Listendeki \"\(x)\"") }
    if let x = rest("engellediğin gönderici: ") { return String(localized: "Listendeki gönderici: \(x)") }
    if let x = rest("gizlenmiş resmi adres: ") { return String(localized: "Gizlenmiş resmi adres: \(x)") }
    if let x = rest("…bet ile biten: ") { return String(localized: "…bet ile biten: \(x)") }
    if let x = rest("kısa link: ") { return String(localized: "Kısa link: \(x)") }
    if let x = rest("şüpheli uzantı: ") { return String(localized: "Şüpheli uzantı: \(x)") }
    if let x = rest("numaralı alan adı: ") { return String(localized: "Numaralı alan adı: \(x)") }
    if r == "0850 numarası" { return String(localized: "0850 numarası") }
    if r == "yurt dışı numarası" { return String(localized: "Yurt dışı numarası") }
    if r == "saldırı modu açık" { return String(localized: "Saldırı modu açık") }
    // "linkte 'x': host", "<kurum> adına kısa link: host", "sahte <kurum> adresi", "<kurum> adına normal numaradan"
    if r.hasPrefix("linkte '"), let q = r.dropFirst(8).firstIndex(of: "'") {
        let kw = String(r.dropFirst(8)[..<q]), host = r[r.index(after: q)...].dropFirst(2)
        return String(localized: "Linkte '\(kw)': \(String(host))")
    }
    if r.hasPrefix("sahte "), r.hasSuffix(" adresi") {
        return String(localized: "Sahte \(String(r.dropFirst(6).dropLast(7))) adresi")
    }
    if let range = r.range(of: " adına ") {
        let brand = String(r[..<range.lowerBound]), what = String(r[range.upperBound...])
        if let host = what.components(separatedBy: "kısa link: ").dropFirst().first { return String(localized: "\(brand) adına kısa link: \(host)") }
        if let host = what.components(separatedBy: "başka adres: ").dropFirst().first { return String(localized: "\(brand) adına başka adres: \(host)") }
        if what == "normal numaradan" { return String(localized: "\(brand) adına normal numaradan") }
    }
    return r.prefix(1).uppercased() + r.dropFirst()
}

extension TransactionKind {
    /// Mesajlar uygulamasında İşlemler'in altındaki klasörün adı (iPhone'daki adıyla birebir).
    var folderName: String {
        switch self {
        case .orders: return String(localized: "Siparişler")
        case .finance: return String(localized: "Finans")
        case .reminders: return String(localized: "Anımsatıcılar")
        case .health: return String(localized: "Sağlık")
        case .publicServices: return String(localized: "Kamu Hizmetleri")
        case .carrier: return String(localized: "Operatör")
        case .others: return String(localized: "Diğerleri")
        }
    }
}
