// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Damper",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "FilterCore", targets: ["FilterCore"]),
        .executable(name: "kontrol", targets: ["kontrol"]),
    ],
    targets: [
        // Filtre motoru. iOS uygulaması ve mesaj filtresi eklentisi bunu kullanacak.
        .target(
            name: "FilterCore",
            resources: [.copy("Resources/rules.json"), .copy("Resources/samples.json"), .copy("Resources/common_words.txt"), .copy("Resources/kinds.json"), .copy("Resources/model.json")]
        ),
        // Mesajları terminalden denemek için: swift run kontrol "mesaj metni"
        .executableTarget(name: "kontrol", dependencies: ["FilterCore"]),
        // Akıllı filtreyi eğitir: swift run egit (training/veri.tsv → Resources/model.json)
        .executableTarget(name: "egit", dependencies: ["FilterCore"]),
        .testTarget(name: "FilterCoreTests", dependencies: ["FilterCore"]),
    ]
)
