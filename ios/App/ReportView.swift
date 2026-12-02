import PhotosUI
import SwiftUI
import Vision
import FilterCore

enum ReportKind: String, CaseIterable, Identifiable {
    case missedSpam = "missed_spam"
    case wronglyBlocked = "wrongly_blocked"
    var id: String { rawValue }
    var title: String { self == .missedSpam ? "Spam geliyor" : "Yanlış engellendi" }
}

/// Kullanıcının bir mesajı bildirdiği ekran. Ekran görüntüsündeki yazı telefonda okunur;
/// sunucuya yalnızca kişisel bilgilerden temizlenmiş metin gider.
struct ReportView: View {
    @State var kind: ReportKind = .missedSpam
    @State var text: String = ""
    @State private var photo: PhotosPickerItem?
    @State private var isReading = false
    @State private var state: SendState = .idle
    @FocusState private var focused: Bool

    enum SendState: Equatable {
        case idle, sending, done(String), failed(String)
    }

    private var scrubbed: String { ReportScrubber.scrub(text.trimmingCharacters(in: .whitespacesAndNewlines)) }
    private var canSend: Bool { scrubbed.count >= 10 && state != .sending }

    var body: some View {
        Form {
            Section {
                Picker("Ne oldu?", selection: $kind) {
                    ForEach(ReportKind.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            } footer: {
                Text(kind == .missedSpam
                     ? "Damper'in engellemediği bir bahis, dolandırıcılık ya da benzeri istenmeyen mesaj."
                     : "Damper'in engellediği ama aslında normal olan bir mesaj.")
            }
            .listRowBackground(Theme.card)

            Section {
                TextEditor(text: $text)
                    .frame(minHeight: 140)
                    .focused($focused)
                    .overlay(alignment: .topLeading) {
                        if text.isEmpty {
                            Text("Mesajı yapıştır ya da ekran görüntüsü seç…")
                                .foregroundStyle(.tertiary)
                                .padding(.top, 8).padding(.leading, 5)
                                .allowsHitTesting(false)
                        }
                    }
                PhotosPicker(selection: $photo, matching: .images) {
                    HStack {
                        Label("Ekran görüntüsünden oku", systemImage: "text.viewfinder")
                        if isReading { Spacer(); ProgressView() }
                    }
                }
            } footer: {
                Text("Ekran görüntüsü telefonundan çıkmaz; içindeki yazı telefonda okunur.")
            }
            .listRowBackground(Theme.card)

            if !scrubbed.isEmpty {
                Section {
                    Text(scrubbed)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                } header: {
                    Text("Gönderilecek metin")
                } footer: {
                    Text("İsim, telefon numarası, e-posta ve uzun numaralar otomatik silindi. Yine de kişisel bir bilgi kaldıysa yukarıdan silebilirsin.")
                }
                .listRowBackground(Theme.card)
            }

            Section {
                Button {
                    Task { await send() }
                } label: {
                    HStack {
                        Text("Gönder")
                        if state == .sending { ProgressView().tint(Theme.ink) }
                    }
                }
                .buttonStyle(AmberButtonStyle())
                .disabled(!canSend)
                .opacity(canSend ? 1 : 0.4)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } footer: {
                switch state {
                case .done(let msg): Text(msg).foregroundStyle(Theme.amber)
                case .failed(let msg): Text(msg).foregroundStyle(Theme.coral)
                default: Text("Bildirimler yapay zekâyla incelenir. Birden fazla kişinin bildirdiği spam kalıpları, kontrol edildikten sonra herkesin listesine eklenir.")
                }
            }
        }
        .nightBackground()
        .navigationTitle("Mesaj bildir")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: photo) { item in
            guard let item else { return }
            Task { await readText(from: item) }
        }
    }

    private func readText(from item: PhotosPickerItem) async {
        isReading = true
        defer { isReading = false; photo = nil }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data)?.cgImage else {
            state = .failed("Görüntü açılamadı.")
            return
        }
        let recognized = await TextReader.read(image)
        if recognized.isEmpty {
            state = .failed("Görüntüde yazı bulunamadı.")
        } else {
            text = recognized
            state = .idle
        }
    }

    private func send() async {
        guard let base = Config.apiBase else { return }
        state = .sending
        var req = URLRequest(url: base.appendingPathComponent("v1/report"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: [
            "kind": kind.rawValue,
            "text": scrubbed,
            "installId": Config.installId,
            "platform": "ios",
        ])
        do {
            let (_, response) = try await URLSession.shared.data(for: req)
            switch (response as? HTTPURLResponse)?.statusCode {
            case 200: state = .done("Teşekkürler! Bildirimin alındı.")
            case 429: state = .failed("Bugün çok fazla bildirim gönderdin, yarın tekrar dene.")
            default: state = .failed("Gönderilemedi. Biraz sonra tekrar dene.")
            }
        } catch {
            state = .failed("Bağlantı kurulamadı. İnternetini kontrol et.")
        }
    }
}

/// Apple Vision ile cihaz üzerinde yazı tanıma.
enum TextReader {
    static func read(_ image: CGImage) async -> String {
        await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false // site adları ve linkler "düzeltilmesin"
            if let langs = try? request.supportedRecognitionLanguages(), langs.contains("tr-TR") {
                request.recognitionLanguages = ["tr-TR", "en-US"]
            }
            guard (try? VNImageRequestHandler(cgImage: image).perform([request])) != nil else { return "" }
            return (request.results ?? [])
                .compactMap { $0.topCandidates(1).first?.string }
                .joined(separator: "\n")
        }.value
    }
}
