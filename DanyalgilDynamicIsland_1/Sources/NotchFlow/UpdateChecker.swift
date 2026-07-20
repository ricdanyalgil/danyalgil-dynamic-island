import AppKit

/// Verifica se há atualização do Danyalgil Notch em uma página sua.
///
/// Como funciona: o app baixa um JSON simples de uma URL (ex.: um arquivo
/// `version.json` num repositório do GitHub ou em qualquer site) no formato:
///
///   { "version": "2.1", "url": "https://seusite.com/danyalgil-notch" }
///
/// Se a versão do JSON for maior que a instalada, a ilha avisa e o menu ✨
/// ganha o link para baixar. A URL pode ser trocada sem recompilar:
///   defaults write com.danyalgil.dynamicisland updateFeedURL "https://…/version.json"
final class UpdateChecker {
    static let currentVersion = "2.1"

    /// URL da página oficial (veja o README para configurar a sua).
    private let defaultFeedURL = "https://raw.githubusercontent.com/ricdanyalgil/danyalgil-dynamic-island/main/version.json"

    var onUpdateAvailable: ((_ version: String, _ url: URL?) -> Void)?
    var onUpToDate: (() -> Void)?

    private(set) var availableVersion: String?
    private(set) var downloadURL: URL?
    private var timer: Timer?

    private var feedURL: URL? {
        let stored = UserDefaults.standard.string(forKey: "updateFeedURL")
        return URL(string: stored ?? defaultFeedURL)
    }

    func start() {
        // Primeira checagem 10s após abrir; depois a cada 12 horas.
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
            self?.check(silent: true)
        }
        timer = Timer.scheduledTimer(withTimeInterval: 43200, repeats: true) { [weak self] _ in
            self?.check(silent: true)
        }
    }

    /// `silent: true` só avisa quando HÁ atualização (checagem automática).
    /// `silent: false` também confirma quando está tudo em dia (checagem manual).
    func check(silent: Bool) {
        guard let url = feedURL else { return }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 15

        URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
            guard let self else { return }
            guard let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let version = json["version"] as? String
            else {
                // Página fora do ar ou ainda não criada — silêncio.
                return
            }
            let link = (json["url"] as? String).flatMap(URL.init(string:))

            DispatchQueue.main.async {
                if Self.isVersion(version, newerThan: Self.currentVersion) {
                    self.availableVersion = version
                    self.downloadURL = link
                    self.onUpdateAvailable?(version, link)
                } else if !silent {
                    self.onUpToDate?()
                }
            }
        }.resume()
    }

    func openDownloadPage() {
        if let url = downloadURL {
            NSWorkspace.shared.open(url)
        }
    }

    /// Compara versões numéricas ("2.1.3" > "2.1").
    static func isVersion(_ a: String, newerThan b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0
            let y = i < pb.count ? pb[i] : 0
            if x != y { return x > y }
        }
        return false
    }
}
