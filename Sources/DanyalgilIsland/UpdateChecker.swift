import AppKit

/// Checks for a Danyalgil Dynamic Island update on a page of yours.
///
/// How it works: the app downloads a simple JSON from a URL (e.g. a
/// `version.json` file in a GitHub repository or on any site) in the format:
///
///   { "version": "2.1", "url": "https://yoursite.com/danyalgil-notch" }
///
/// If the JSON's version is higher than the installed one, the island notifies
/// and the ✨ menu gets a download link. The URL can be changed without recompiling:
///   defaults write com.danyalgil.dynamicisland updateFeedURL "https://…/version.json"
final class UpdateChecker {
    static let currentVersion = "2.2.0"

    /// Official page URL (see the README to configure your own).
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
        // First check 10s after launch; then every 12 hours.
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
            self?.check(silent: true)
        }
        timer = Timer.scheduledTimer(withTimeInterval: 43200, repeats: true) { [weak self] _ in
            self?.check(silent: true)
        }
    }

    /// `silent: true` only notifies when there IS an update (automatic check).
    /// `silent: false` also confirms when everything is up to date (manual check).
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
                // Page down or not created yet — stay silent.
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

    /// Compares numeric versions ("2.1.3" > "2.1").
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
