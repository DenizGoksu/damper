import SwiftUI
import FilterCore

@main
struct DamperApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase
    /// Geliştirme sürümünde ekran görüntüsü için: `-baslangicSekmesi 1` ile Dene sekmesinde açılır.
    @State private var tab = UserDefaults.standard.integer(forKey: "baslangicSekmesi")

    init() { Theme.applyAppearance() }

    var body: some Scene {
        WindowGroup {
            TabView(selection: $tab) {
                StatusView()
                    .tabItem { Label("Damper", image: "SekmeLogo") }
                    .tag(0)
                TryView()
                    .tabItem { Label("Dene", systemImage: "text.magnifyingglass") }
                    .tag(1)
                WordsView()
                    .tabItem { Label("Kurallarım", systemImage: "slider.horizontal.3") }
                    .tag(2)
            }
            .tint(Theme.amber)
            .preferredColorScheme(.dark)
            .foregroundStyle(Theme.text)
            .environmentObject(model)
            .task { await model.updateRulesIfNeeded() }
            // Mesajlar'daki bildirim ekranında eklenen kelimeler uygulamaya dönünce görünsün
            .onChange(of: scenePhase) { phase in if phase == .active { model.reloadFromStore() } }
        }
    }
}

/// Uygulama durumu. Kelimeler ortak klasöre (App Group) yazılır; filtre eklentisi oradan okur.
@MainActor
final class AppModel: ObservableObject {
    private let store = RuleStore()

    @Published var blockWords: [String] { didSet { store.blockWords = blockWords; rebuild() } }
    @Published var allowWords: [String] { didSet { store.allowWords = allowWords; rebuild() } }
    @Published var strictMode: Bool { didSet { store.strictMode = strictMode; rebuild() } }
    @Published var block0850: Bool { didSet { store.block0850 = block0850; rebuild() } }
    @Published var blockForeign: Bool { didSet { store.blockForeign = blockForeign; rebuild() } }
    @Published var sortFolders: Bool { didSet { store.sortFolders = sortFolders; rebuild() } }
    @Published var smartFilter: Bool { didSet { store.smartFilter = smartFilter; rebuild() } }
    @Published private(set) var attackModeUntil: Date?
    @Published private(set) var router: MessageRouter?
    @Published private(set) var filter: SpamFilter?
    @Published private(set) var rulesVersion = 0
    @Published private(set) var rulesUpdatedAt: Date?
    @Published private(set) var updateMessage: String?
    @Published private(set) var isUpdating = false

    init() {
        blockWords = store.blockWords
        allowWords = store.allowWords
        strictMode = store.strictMode
        block0850 = store.block0850
        blockForeign = store.blockForeign
        sortFolders = store.sortFolders
        smartFilter = store.smartFilter
        rebuild()
    }

    private func rebuild() {
        attackModeUntil = store.isAttackModeActive() ? store.attackModeUntil : nil
        filter = try? store.makeFilter()
        router = try? MessageRouter(store: store)
        rulesVersion = store.rulesVersion
        rulesUpdatedAt = store.rulesUpdatedAt
    }

    func evaluate(_ text: String, sender: String? = nil) -> Verdict? { filter?.evaluate(text, sender: sender) }

    /// Uygulama açıldığında: Mesajlar'daki bildirim ekranı listelere kelime eklemiş olabilir.
    func reloadFromStore() {
        if blockWords != store.blockWords { blockWords = store.blockWords }
        if allowWords != store.allowWords { allowWords = store.allowWords }
        rebuild() // saldırı modunun süresi dolmuş olabilir
    }

    // MARK: Saldırı modu

    func startAttackMode(hours: Int) {
        store.attackModeUntil = Date().addingTimeInterval(TimeInterval(hours) * 3600)
        rebuild()
    }

    func stopAttackMode() {
        store.attackModeUntil = nil
        rebuild()
    }

    // MARK: Yedek

    /// Kelime listelerinin düz metin yedeği (başka telefona taşımak ya da paylaşmak için).
    var backupText: String {
        var lines = ["# Damper kelime listesi", "[hep durdur]"] + blockWords
        lines += ["", "[hep geçir]"] + allowWords
        return lines.joined(separator: "\n")
    }

    /// Yedek metnini içe aktarır; mevcut kelimeler korunur. Eklenen kelime sayısını döndürür.
    @discardableResult
    func importBackup(_ text: String) -> Int {
        var section = 0, added = 0
        var block = blockWords, allow = allowWords
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            if line.lowercased().hasPrefix("[hep durdur") { section = 0; continue }
            if line.lowercased().hasPrefix("[hep geç") { section = 1; continue }
            let text = UserWordSpec(stored: line).text
            guard !text.isEmpty, text.count <= 80 else { continue }
            func exists(_ l: [String]) -> Bool { l.contains { UserWordSpec(stored: $0).text.caseInsensitiveCompare(text) == .orderedSame } }
            if section == 0, !exists(block) { block.append(line); added += 1 }
            if section == 1, !exists(allow) { allow.append(line); added += 1 }
        }
        blockWords = block
        allowWords = allow
        return added
    }

    func route(_ text: String, sender: String? = nil) -> (MessageDestination, Verdict)? { router?.route(text, sender: sender) }

    // MARK: Kural güncelleme

    func updateRulesIfNeeded() async {
        guard Config.rulesURL != nil else { return }
        if let last = store.rulesUpdatedAt, Date().timeIntervalSince(last) < 24 * 3600 { return }
        await updateRules()
    }

    func updateRules() async {
        guard let url = Config.rulesURL, !isUpdating else { return }
        isUpdating = true
        defer { isUpdating = false }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let rules = try JSONDecoder().decode(RuleSet.self, from: data)
            if rules.version <= rulesVersion, store.rulesUpdatedAt != nil {
                updateMessage = String(localized: "Liste zaten güncel.")
                return
            }
            try store.install(rulesData: data) // doğrulamadan geçemezse hata fırlatır, eski liste kalır
            updateMessage = String(localized: "Liste güncellendi (sürüm \(rules.version)).")
        } catch is RuleValidation.Failure {
            updateMessage = String(localized: "Yeni liste güvenlik kontrolünden geçemedi, mevcut liste kullanılmaya devam ediyor.")
        } catch {
            updateMessage = String(localized: "Güncelleme şu an yapılamadı. İnternet bağlantını kontrol et.")
        }
        rebuild()
    }
}
