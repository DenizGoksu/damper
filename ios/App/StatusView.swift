import SwiftUI

/// Ana ekran: Damper'in ne yaptığı, nasıl açılacağı ve neye söz verdiği.
struct StatusView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    hero
                    setup
                    AttackModeCard()
                    folders
                    atSource
                    promises
                    if Config.reportsEnabled { report }
                    listInfo
                    Text("Damper \(Config.appVersion) · ücretsiz, reklamsız, açık kaynak")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(Theme.ink)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: Bölümler

    private var header: some View {
        HStack(spacing: 12) {
            LogoMark(size: 34)
            Text("Damper").font(Theme.display(30, relativeTo: .largeTitle))
            Spacer()
            Text("Liste v\(model.rulesVersion)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Theme.amber, in: Capsule())
        }
        .padding(.top, 12)
    }

    private var hero: some View {
        NightCard {
            HStack(spacing: 8) {
                Circle().fill(Theme.amber).frame(width: 9, height: 9)
                Eyebrow(text: "Devrede", color: Theme.amber)
            }
            Text("Kapak kapalı.")
                .font(Theme.display(40, relativeTo: .largeTitle))
            Text("Tanımadığın numaralardan gelen her SMS önce bana uğrar. Kurallarım ve akıllı filtrem birlikte karar verir; kargon, bankan ve tanıdıkların her zamanki gibi geçer.")
                .font(.body)
                .foregroundStyle(Theme.text.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "Devreye al")
            NightCard(padding: 18) {
                ForEach(Array(setupSteps.enumerated()), id: \.offset) { i, step in
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Text("\(i + 1)")
                            .font(Theme.display(22, relativeTo: .title3))
                            .foregroundStyle(Theme.amber)
                            .frame(width: 18)
                        Text(step).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button("Ayarlar'ı aç") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(AmberButtonStyle())
                .padding(.top, 4)
            }
        }
    }

    /// Mesajlar uygulamasında hangi klasöre ne gider (Filtreler menüsü).
    private var folders: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "Mesajlar'da nereye gider?")
            NightCard(padding: 18) {
                FolderRow(icon: "trash", color: Theme.coral, title: "İstenmeyen",
                          detail: "Bahis, dolandırıcılık, sahte kredi ve iş teklifleri. Bildirim gelmez.")
                Divider().overlay(Theme.line)
                FolderRow(icon: "shippingbox", color: Theme.amber, title: "İşlemler",
                          detail: "Kargo, banka, doğrulama kodu, fatura, randevu.", dimmed: !model.sortFolders)
                Divider().overlay(Theme.line)
                FolderRow(icon: "megaphone", color: Theme.muted, title: "Promosyon",
                          detail: "Mağaza ve operatör reklamları. Engellenmez, kenara ayrılır.", dimmed: !model.sortFolders)
                Toggle("İşlemler ve Promosyon'a ayır", isOn: $model.sortFolders)
                    .tint(Theme.amber)
                    .font(.subheadline.weight(.semibold))
                Text(model.sortFolders
                     ? "Mesajlar uygulamasında sol üstteki Filtreler'den bu klasörleri görürsün."
                     : "Kapalı: bahis ve dolandırıcılık dışındaki her şey gelen kutusuna düşer.")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    /// Filtre mesajı sadece klasöre taşır; gönderen yazmaya devam eder. Kaynağında durdurmanın iki resmî yolu.
    private var atSource: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "Kaynağında durdur")
            NightCard(padding: 18) {
                SourceLink(url: Config.iysURL, icon: "megaphone",
                           title: "Yasal reklamlardan çık",
                           detail: "Markaların reklam SMS'lerini e-Devlet şifrenle İYS'den tek tek ya da toptan kapat.")
                Divider().overlay(Theme.line)
                SourceLink(url: Config.ihbarURL, icon: "flag",
                           title: "Yasa dışı bahsi ihbar et",
                           detail: "Mesajdaki site adresini ihbarweb.org.tr'ye bildir; site erişime kapatılabilir.")
            }
        }
    }

    private var promises: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "Sözüm")
            NightCard(padding: 18) {
                Promise(icon: "person.crop.circle.badge.checkmark",
                        text: "Rehberindeki kişilerin mesajlarına hiç bakmam.")
                Promise(icon: "tray.full",
                        text: "Kapakta kalan mesajı silmem. Mesajlar uygulamasında Filtreler › İstenmeyen klasöründe durur.")
                Promise(icon: "shippingbox",
                        text: "Kargo, banka şifresi ve alışveriş bildirimleri her zaman geçer.")
                Promise(icon: "lock",
                        text: "Mesajların telefonundan hiçbir yere gitmez. İnternete yalnızca kelime listemi güncellemek için çıkarım.")
            }
        }
    }

    private var report: some View {
        NavigationLink {
            ReportView()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "exclamationmark.bubble.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.amber)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Kaçırdığım bir mesaj mı var?").font(.headline)
                    Text("Bildir, listeye eklensin; herkes korunsun.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Theme.muted)
            }
            .padding(18)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var listInfo: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "Kelime listesi")
            NightCard(padding: 18) {
                InfoLine(label: "Sürüm", value: "\(model.rulesVersion)")
                if let date = model.rulesUpdatedAt {
                    InfoLine(label: "Son güncelleme", value: date.formatted(date: .abbreviated, time: .shortened))
                }
                if Config.rulesURL != nil {
                    Button {
                        Task { await model.updateRules() }
                    } label: {
                        HStack {
                            Label("Şimdi güncelle", systemImage: "arrow.clockwise")
                            if model.isUpdating { Spacer(); ProgressView() }
                        }
                    }
                    .disabled(model.isUpdating)
                    .foregroundStyle(Theme.amber)
                }
                if let msg = model.updateMessage {
                    Text(msg).font(.footnote).foregroundStyle(Theme.muted)
                }
            }
        }
    }

    private var setupSteps: [LocalizedStringKey] {
        if #available(iOS 18, *) {
            return [
                "Ayarlar › Uygulamalar › Mesajlar'a gir.",
                "Bilinmeyen ve Spam'e dokun.",
                "SMS Filtreleme altında Damper'i seç.",
            ]
        } else {
            return [
                "Ayarlar › Mesajlar'a gir.",
                "Bilinmeyen ve Spam'e dokun.",
                "SMS Filtreleme altında Damper'i seç.",
            ]
        }
    }
}

private struct FolderRow: View {
    let icon: String
    let color: Color
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var dimmed = false

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 38, height: 38)
                .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .opacity(dimmed ? 0.45 : 1)
        .accessibilityElement(children: .combine)
    }
}

private struct SourceLink: View {
    let url: URL
    let icon: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        Link(destination: url) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: icon)
                    .foregroundStyle(Theme.amber)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline).foregroundStyle(Theme.text)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").font(.footnote).foregroundStyle(Theme.muted)
            }
        }
    }
}

private struct Promise: View {
    let icon: String
    let text: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .foregroundStyle(Theme.amber)
                .frame(width: 24)
            Text(text)
                .foregroundStyle(Theme.text.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct InfoLine: View {
    let label: LocalizedStringKey
    let value: String

    var body: some View {
        HStack {
            Text(label).foregroundStyle(Theme.muted)
            Spacer()
            Text(value).monospacedDigit()
        }
    }
}

/// SMS bombardımanında tek dokunuşla: belli bir süre tanımadığın numaralardan gelen her şey İstenmeyen'e,
/// doğrulama kodu, kargo ve banka mesajları yine geçer. Süre dolunca kendiliğinden kapanır.
private struct AttackModeCard: View {
    @EnvironmentObject private var model: AppModel
    @State private var askingDuration = false
    static let durations = [1, 2, 3, 6, 12, 24]

    /// Anahtar: açmaya çalışınca önce süre sorulur; kapatınca hemen kapanır.
    private var isOn: Binding<Bool> {
        Binding(get: { model.attackModeUntil != nil || askingDuration },
                set: { on in if on { askingDuration = true } else { model.stopAttackMode() } })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: "Saldırı modu", color: model.attackModeUntil == nil ? Theme.muted : Theme.coral)
            NightCard(padding: 18) {
                Toggle(isOn: isOn) {
                    HStack(spacing: 8) {
                        Image(systemName: "shield.lefthalf.filled")
                            .foregroundStyle(model.attackModeUntil == nil ? Theme.muted : Theme.coral)
                        Text("Saldırı modu").font(.headline)
                    }
                }
                .tint(Theme.coral)
                if let until = model.attackModeUntil {
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Kalan süre: \(Self.remaining(until.timeIntervalSince(context.date)))")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.coral)
                                .onChange(of: context.date >= until) { expired in if expired { model.reloadFromStore() } }
                            Text("Kendiliğinden kapanacağı saat: \(until.formatted(date: .omitted, time: .shortened))")
                                .font(.footnote)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                    Text("Tanımadığın numaralardan gelen her SMS İstenmeyen'e gidiyor. Doğrulama kodu, kargo ve banka mesajları ile Hep geçir listen yine geçer.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("SMS bombardımanı mı var? Açınca, seçtiğin süre boyunca tanımadığın numaralardan gelen her şeyi İstenmeyen'e atarım. Doğrulama kodu, kargo ve banka mesajları yine gelir. Süre bitince kendiliğimden kapanırım.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .confirmationDialog("Kaç saat açık kalsın?", isPresented: $askingDuration, titleVisibility: .visible) {
            ForEach(Self.durations, id: \.self) { h in
                Button("\(h) saat") { model.startAttackMode(hours: h) }
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Süre dolunca kendiliğimden kapanırım; istersen daha önce de kapatabilirsin.")
        }
    }

    static func remaining(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded(.up)))
        let f = DateComponentsFormatter()
        f.allowedUnits = minutes >= 60 ? [.hour, .minute] : [.minute]
        f.unitsStyle = .short
        return f.string(from: TimeInterval(minutes * 60)) ?? "\(minutes) dk"
    }
}
