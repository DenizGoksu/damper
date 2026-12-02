import SwiftUI
import FilterCore

/// Kullanıcının kendi kuralları: iki anahtar, engelleme ve izin listesi.
struct WordsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var newBlock = ""
    @State private var newAllow = ""
    @State private var importMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Sıkı mod", isOn: $model.strictMode)
                } footer: {
                    Text("Çok spam alıyorsan aç. Daha az mesaj kaçar; ama nadiren normal bir mesaj da kapakta kalabilir.")
                        .foregroundStyle(Theme.muted)
                }
                .listRowBackground(Theme.card)

                Section {
                    Toggle("Akıllı filtre", isOn: $model.smartFilter)
                } footer: {
                    Text("Telefonda çalışan küçük bir model, kurallarımın tanımadığı yeni bahis ve dolandırıcılık mesajlarını sezmeme yardım eder. Tek başına mesaj engellemez; internete çıkmaz.")
                        .foregroundStyle(Theme.muted)
                }
                .listRowBackground(Theme.card)

                Section {
                    Toggle("0850 numaralarını durdur", isOn: $model.block0850)
                } footer: {
                    Text("0850 ile başlayan numaralardan gelen SMS'leri kapakta tutarım. Bildirimlerini 0850'den gönderen bir firma varsa adını ya da numarasını Hep geçir'e ekle.")
                        .foregroundStyle(Theme.muted)
                }
                .listRowBackground(Theme.card)

                Section {
                    Toggle("Yurt dışı numaralarını durdur", isOn: $model.blockForeign)
                } footer: {
                    Text("+90 dışındaki numaralardan gelen SMS'leri İstenmeyen'e atarım. Yurt dışından mesaj bekliyorsan numarayı Hep geçir'e ekle.")
                        .foregroundStyle(Theme.muted)
                }
                .listRowBackground(Theme.card)

                WordSection(
                    title: "Hep durdur",
                    footer: "Mesajda ya da gönderici adında / numarasında geçerse her zaman kapakta tutarım. Örn: yeni çıkan bir bahis sitesinin adı ya da 0850 222.",
                    placeholder: "Kelime, gönderici ya da numara ekle",
                    words: $model.blockWords,
                    draft: $newBlock,
                    warnsRisky: true)

                WordSection(
                    title: "Hep geçir",
                    footer: "Mesajda ya da göndericide geçerse hiç dokunmam. Örn: alışveriş yaptığın bir mağazanın adı ya da bir numara.",
                    placeholder: "Kelime, gönderici ya da numara ekle",
                    words: $model.allowWords,
                    draft: $newAllow,
                    warnsRisky: false)
            }
            .nightBackground()
            .navigationTitle("Kurallarım")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        ShareLink(item: model.backupText) { Label("Listeyi yedekle / paylaş", systemImage: "square.and.arrow.up") }
                        Button {
                            if let text = UIPasteboard.general.string { importMessage = String(localized: "\(model.importBackup(text)) kelime eklendi.") }
                            else { importMessage = String(localized: "Panoda metin yok.") }
                        } label: { Label("Panodan içe aktar", systemImage: "doc.on.clipboard") }
                    } label: { Image(systemName: "ellipsis.circle") }
                    .accessibilityLabel("Yedekle ve içe aktar")
                }
                ToolbarItem(placement: .topBarTrailing) { EditButton() }
            }
            .alert(importMessage ?? "", isPresented: Binding(get: { importMessage != nil }, set: { if !$0 { importMessage = nil } })) {
                Button("Tamam", role: .cancel) {}
            }
            .onAppear { model.reloadFromStore() }
        }
    }
}

private struct WordSection: View {
    let title: LocalizedStringKey
    let footer: LocalizedStringKey
    let placeholder: LocalizedStringKey
    @Binding var words: [String]
    @Binding var draft: String
    /// "Hep durdur" listesinde: kelime normal mesajları da yakalayacaksa eklemeden önce uyar.
    let warnsRisky: Bool
    @State private var mode: RuleSet.MatchMode = .prefix

    var body: some View {
        Section {
            ForEach(words, id: \.self) { stored in
                let spec = UserWordSpec(stored: stored)
                HStack {
                    Text(spec.text)
                    Spacer()
                    Text(spec.mode.shortLabel).font(.footnote).foregroundStyle(Theme.muted)
                }
                .contextMenu {
                    ForEach(RuleSet.MatchMode.allCases, id: \.self) { m in
                        Button { change(stored, to: m) } label: {
                            Label(m.label, systemImage: m == spec.mode ? "checkmark" : "")
                        }
                    }
                }
                .accessibilityHint("Basılı tutarak nasıl eşleşeceğini değiştirebilirsin")
            }
            .onDelete { words.remove(atOffsets: $0) }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    TextField(placeholder, text: $draft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .onSubmit(add)
                    Button(action: add) { Image(systemName: "plus.circle.fill").font(.title3) }
                        .disabled(spec.text.isEmpty)
                        .accessibilityLabel("Ekle")
                }
                if !spec.text.isEmpty, SpamFilter.numberWord(spec.text) == nil {
                    Picker("Nasıl eşleşsin?", selection: $mode) {
                        ForEach(RuleSet.MatchMode.allCases, id: \.self) { Text($0.shortLabel).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Text(mode.example(spec.text)).font(.footnote).foregroundStyle(Theme.muted)
                    if warnsRisky, !risky.isEmpty {
                        Label {
                            Text("Dikkat: \(risky.joined(separator: ", ")) gibi normal kelimeleri de yakalar. \(mode == .exact ? "" : String(localized: "\"Tam kelime\" seçmeyi düşün."))")
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                        }
                        .font(.footnote)
                        .foregroundStyle(.orange)
                    }
                }
            }
        } header: {
            Text(title)
        } footer: {
            Text(footer).foregroundStyle(Theme.muted)
        }
        .listRowBackground(Theme.card)
    }

    private var spec: UserWordSpec {
        UserWordSpec(text: draft.trimmingCharacters(in: CharacterSet(charactersIn: "=* ").union(.whitespacesAndNewlines)), mode: mode)
    }

    private var risky: [String] { SpamFilter.riskyMatches(for: spec) }

    private func add() {
        let s = spec
        guard !s.text.isEmpty else { return }
        words.removeAll { UserWordSpec(stored: $0).text.caseInsensitiveCompare(s.text) == .orderedSame }
        words.append(s.stored)
        draft = ""
        mode = .prefix
    }

    private func change(_ stored: String, to m: RuleSet.MatchMode) {
        guard let i = words.firstIndex(of: stored) else { return }
        var s = UserWordSpec(stored: stored)
        s.mode = m
        words[i] = s.stored
    }
}

extension RuleSet.MatchMode {
    var shortLabel: String {
        switch self {
        case .prefix: return String(localized: "Başı")
        case .exact: return String(localized: "Tam kelime")
        case .contains: return String(localized: "İçinde")
        }
    }
    var label: String {
        switch self {
        case .prefix: return String(localized: "Kelimenin başı")
        case .exact: return String(localized: "Tam kelime")
        case .contains: return String(localized: "Kelimenin içinde")
        }
    }
    func example(_ w: String) -> String {
        switch self {
        case .prefix: return String(localized: "\"\(w)\" ile başlayan kelimeler: \(w), \(w)365, \(w)park")
        case .exact: return String(localized: "Sadece tek başına \"\(w)\" yazılırsa")
        case .contains: return String(localized: "Kelimenin herhangi bir yerinde: süper\(w), \(w)park")
        }
    }
}
