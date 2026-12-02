import IdentityLookup
import IdentityLookupUI
import SwiftUI
import FilterCore

/// Mesajlar'da tanımadığın bir numaranın mesajında "İstenmeyen olarak bildir" / "İstenmeyen değil" deyince açılan ekran.
/// Kullanıcı göndereni ya da mesajdan çıkan kelimeleri kendi listesine tek dokunuşla ekler.
/// Hiçbir şey internete gönderilmez; listeler uygulamayla ortak klasöre (App Group) yazılır.
final class ReportViewController: ILClassificationUIExtensionViewController {
    private let state = ReportState()

    override func viewDidLoad() {
        super.viewDidLoad()
        let host = UIHostingController(rootView: ReportScreen(state: state) { [weak self] ready in
            self?.extensionContext.isReadyForClassificationResponse = ready
        })
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.view.backgroundColor = .clear
        view.backgroundColor = UIColor(red: 0.043, green: 0.078, blue: 0.141, alpha: 1)
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }

    override func prepare(for request: ILClassificationRequest) {
        guard let messages = (request as? ILMessageClassificationRequest)?.messageCommunications else { return }
        state.load(body: messages.last?.messageBody ?? "", sender: messages.last?.sender)
    }

    /// Kullanıcı "Bitti"ye basınca çağrılır: seçilenleri listelere yazar ve iOS'a kararı bildirir.
    override func classificationResponse(for request: ILClassificationRequest) -> ILClassificationResponse {
        state.save()
        return ILClassificationResponse(action: state.isJunk == false ? .reportNotJunk : .reportJunk)
    }
}

@MainActor
final class ReportState: ObservableObject {
    @Published var body = ""
    @Published var sender: String?
    @Published var destination: MessageDestination?
    @Published var verdict: Verdict?
    @Published var candidates: [String] = []
    /// nil: henüz seçilmedi
    @Published var isJunk: Bool?
    @Published var chosenWords: Set<String> = []
    @Published var includeSender = true

    func load(body: String, sender: String?) {
        self.body = body
        self.sender = sender?.isEmpty == false ? sender : nil
        guard let router = try? MessageRouter(store: RuleStore()) else { return }
        let (dest, v) = router.route(body, sender: self.sender)
        destination = dest
        verdict = v
        candidates = router.filter.blockCandidates(body)
        chosenWords = Set(candidates.prefix(1))
        // Kararı kullanıcı verir; Damper'ın görüşü sadece yol gösterir
        isJunk = nil
    }

    func save() {
        guard let isJunk else { return }
        let store = RuleStore()
        func add(_ word: String, to list: inout [String]) {
            if !list.contains(where: { UserWordSpec(stored: $0).text.caseInsensitiveCompare(word) == .orderedSame }) {
                list.append(word)
            }
        }
        if isJunk {
            var block = store.blockWords
            if includeSender, let sender { add(sender, to: &block) }
            for w in candidates where chosenWords.contains(w) { add(w, to: &block) }
            store.blockWords = block
        } else if includeSender, let sender {
            var allow = store.allowWords
            add(sender, to: &allow)
            store.allowWords = allow
        }
    }
}

private enum C {
    static let ink = Color(red: 0.043, green: 0.078, blue: 0.141)
    static let card = Color(red: 0.082, green: 0.137, blue: 0.227)
    static let amber = Color(red: 1, green: 0.69, blue: 0.125)
    static let coral = Color(red: 1, green: 0.353, blue: 0.31)
    static let text = Color(red: 0.91, green: 0.93, blue: 0.96)
    static let muted = Color(red: 0.62, green: 0.69, blue: 0.78)
}

struct ReportScreen: View {
    @ObservedObject var state: ReportState
    let setReady: (Bool) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Damper").font(.title2.weight(.heavy)).foregroundStyle(C.amber)
                if !state.body.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        if let s = state.sender { Text(s).font(.caption.weight(.semibold)).foregroundStyle(C.muted) }
                        Text(state.body).font(.callout).foregroundStyle(C.text).lineLimit(6)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(C.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                if let v = state.verdict { opinion(v) }

                Text("Bu mesaj ne?").font(.headline).foregroundStyle(C.text)
                HStack(spacing: 10) {
                    choice("İstenmeyen", selected: state.isJunk == true, color: C.coral) { state.isJunk = true; setReady(true) }
                    choice("İstenmeyen değil", selected: state.isJunk == false, color: C.amber) { state.isJunk = false; setReady(true) }
                }

                if state.isJunk == true { junkOptions }
                if state.isJunk == false, let s = state.sender {
                    Toggle("\(s) hep geçsin", isOn: $state.includeSender).tint(C.amber).foregroundStyle(C.text)
                    Text("Bu göndericiden gelen mesajları bir daha hiç durdurmam.").font(.footnote).foregroundStyle(C.muted)
                }
                if state.isJunk != nil {
                    Text("Seçtiklerin Damper'daki Kurallarım listene eklenir. Hiçbir şey internete gönderilmez. Bitirmek için Bitti'ye dokun.")
                        .font(.footnote).foregroundStyle(C.muted)
                }
            }
            .padding(20)
        }
        .background(C.ink)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder private var junkOptions: some View {
        if let s = state.sender {
            Toggle("\(s) hep dursun", isOn: $state.includeSender).tint(C.amber).foregroundStyle(C.text)
        }
        if !state.candidates.isEmpty {
            Text("Bu kelimeler geçen mesajları da durdur:").font(.subheadline).foregroundStyle(C.muted)
            ForEach(state.candidates, id: \.self) { w in
                Button {
                    if state.chosenWords.contains(w) { state.chosenWords.remove(w) } else { state.chosenWords.insert(w) }
                } label: {
                    HStack {
                        Image(systemName: state.chosenWords.contains(w) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(state.chosenWords.contains(w) ? C.amber : C.muted)
                        Text(w).foregroundStyle(C.text)
                        Spacer()
                    }
                }
                .accessibilityAddTraits(state.chosenWords.contains(w) ? .isSelected : [])
            }
        }
    }

    private func opinion(_ v: Verdict) -> some View {
        let (title, color): (String, Color) = {
            switch state.destination {
            case .junk: return (String(localized: "Bence: \(v.categoryLabel.map(loc) ?? "spam")"), C.coral)
            case .transactions(let k): return (String(localized: "Bence: \(loc(k.label)) mesajı"), C.amber)
            case .promotions: return (String(localized: "Bence: normal bir reklam"), C.muted)
            default: return (String(localized: "Bence: normal mesaj"), C.amber)
            }
        }()
        return Label(title, systemImage: state.destination == .junk ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(color)
    }

    private func choice(_ title: LocalizedStringKey, selected: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 48)
                .foregroundStyle(selected ? C.ink : C.text)
                .background(selected ? color : C.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
