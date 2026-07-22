import AppKit
import CryptoKit
import Security

/// Checks the official JSON feed and installs ZIP updates in place.
/// Updates are downloaded only over HTTPS, matched against the feed's SHA-256,
/// validated as the same application, then atomically replace the current app.
final class UpdateChecker {
    static let fallbackVersion = "2.4.2"

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? fallbackVersion
    }

    private struct Feed: Decodable {
        let version: String
        let url: String?
        let sha256: String?
    }

    enum UpdateError: LocalizedError {
        case invalidResponse
        case insecureDownload
        case unsupportedPackage
        case checksumMismatch
        case extractionFailed
        case invalidApplication
        case installationLocation

        var errorDescription: String? {
            switch self {
            case .invalidResponse: return "The update server returned an invalid response."
            case .insecureDownload: return "The update download is not using HTTPS."
            case .unsupportedPackage: return "The update is not a supported ZIP package."
            case .checksumMismatch: return "The downloaded update failed its security check."
            case .extractionFailed: return "The update package could not be extracted."
            case .invalidApplication: return "The package does not contain a valid Danyalgil Dynamic Island app."
            case .installationLocation: return "The current application cannot be updated in its present location."
            }
        }
    }

    private let defaultFeedURL = "https://raw.githubusercontent.com/ricdanyalgil/danyalgil-dynamic-island/main/version.json"

    var onUpdateAvailable: ((_ version: String, _ url: URL?) -> Void)?
    var onUpToDate: (() -> Void)?
    var onInstallStarted: ((_ version: String) -> Void)?
    var onInstallFailed: ((_ version: String, _ message: String) -> Void)?
    var onInstallReady: ((_ version: String, _ applicationURL: URL) -> Void)?

    private(set) var availableVersion: String?
    private(set) var downloadURL: URL?
    private var expectedSHA256: String?
    private var timer: Timer?
    private var isChecking = false
    private var isInstalling = false

    private var feedURL: URL? {
        let stored = UserDefaults.standard.string(forKey: "updateFeedURL")
        return URL(string: stored ?? defaultFeedURL)
    }

    func start() {
        // Check shortly after every launch, then periodically while the app is running.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.check(silent: true)
        }
        timer = Timer.scheduledTimer(withTimeInterval: 21_600, repeats: true) { [weak self] _ in
            self?.check(silent: true)
        }
    }

    /// `silent: true` suppresses the "already up to date" confirmation only.
    func check(silent: Bool) {
        guard !isChecking, !isInstalling, let url = feedURL else { return }
        isChecking = true

        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.timeoutInterval = 15

        URLSession.shared.dataTask(with: request) { [weak self] data, response, _ in
            guard let self else { return }
            let feed: Feed?
            if let http = response as? HTTPURLResponse,
               (200..<300).contains(http.statusCode),
               let data {
                feed = try? JSONDecoder().decode(Feed.self, from: data)
            } else {
                feed = nil
            }

            DispatchQueue.main.async {
                self.isChecking = false
                guard let feed else { return }
                let link = feed.url.flatMap(URL.init(string:))

                if Self.isVersion(feed.version, newerThan: Self.currentVersion) {
                    self.availableVersion = feed.version
                    self.downloadURL = link
                    self.expectedSHA256 = feed.sha256?.lowercased()
                    self.onUpdateAvailable?(feed.version, link)
                    self.installAvailableUpdate()
                } else if !silent {
                    self.onUpToDate?()
                }
            }
        }.resume()
    }

    func installAvailableUpdate() {
        guard !isInstalling,
              let version = availableVersion,
              let url = downloadURL
        else { return }

        guard url.scheme?.lowercased() == "https" else {
            fail(version: version, error: UpdateError.insecureDownload)
            return
        }
        guard url.pathExtension.lowercased() == "zip" else {
            fail(version: version, error: UpdateError.unsupportedPackage)
            return
        }

        isInstalling = true
        onInstallStarted?(version)
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.timeoutInterval = 120

        URLSession.shared.downloadTask(with: request) { [weak self] temporaryURL, response, networkError in
            guard let self else { return }
            do {
                if let networkError { throw networkError }
                guard let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode),
                      let temporaryURL
                else { throw UpdateError.invalidResponse }

                let applicationURL = try self.prepareAndInstall(
                    archiveURL: temporaryURL,
                    expectedVersion: version
                )
                DispatchQueue.main.async {
                    self.isInstalling = false
                    self.onInstallReady?(version, applicationURL)
                }
            } catch {
                DispatchQueue.main.async {
                    self.fail(version: version, error: error)
                }
            }
        }.resume()
    }

    func openDownloadPage() {
        if let url = downloadURL { NSWorkspace.shared.open(url) }
    }

    private func prepareAndInstall(archiveURL: URL, expectedVersion: String) throws -> URL {
        let manager = FileManager.default
        let workspace = manager.temporaryDirectory
            .appendingPathComponent("DanyalgilUpdate-\(UUID().uuidString)", isDirectory: true)
        try manager.createDirectory(at: workspace, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: workspace) }

        let savedArchive = workspace.appendingPathComponent("update.zip")
        try manager.copyItem(at: archiveURL, to: savedArchive)

        guard let expectedSHA256, !expectedSHA256.isEmpty else {
            throw UpdateError.checksumMismatch
        }
        let archiveData = try Data(contentsOf: savedArchive, options: .mappedIfSafe)
        let actualSHA256 = SHA256.hash(data: archiveData)
            .map { String(format: "%02x", $0) }
            .joined()
        guard actualSHA256 == expectedSHA256 else {
            throw UpdateError.checksumMismatch
        }

        let extracted = workspace.appendingPathComponent("extracted", isDirectory: true)
        try manager.createDirectory(at: extracted, withIntermediateDirectories: true)
        let extractor = Process()
        extractor.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        extractor.arguments = ["-x", "-k", savedArchive.path, extracted.path]
        try extractor.run()
        extractor.waitUntilExit()
        guard extractor.terminationStatus == 0 else { throw UpdateError.extractionFailed }

        let candidate = extracted.appendingPathComponent("Danyalgil Dynamic Island.app")
        guard manager.fileExists(atPath: candidate.path),
              let bundle = Bundle(url: candidate),
              bundle.bundleIdentifier == Bundle.main.bundleIdentifier,
              bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String == expectedVersion
        else { throw UpdateError.invalidApplication }

        var staticCode: SecStaticCode?
        guard SecStaticCodeCreateWithPath(candidate as CFURL, [], &staticCode) == errSecSuccess,
              let staticCode,
              SecStaticCodeCheckValidity(staticCode, [], nil) == errSecSuccess
        else { throw UpdateError.invalidApplication }

        let currentApplication = Bundle.main.bundleURL.standardizedFileURL
        guard currentApplication.pathExtension.lowercased() == "app" else {
            throw UpdateError.installationLocation
        }
        let parent = currentApplication.deletingLastPathComponent()
        guard manager.isWritableFile(atPath: parent.path) else {
            throw UpdateError.installationLocation
        }

        let staged = parent.appendingPathComponent(".Danyalgil Dynamic Island.update.app")
        if manager.fileExists(atPath: staged.path) { try manager.removeItem(at: staged) }
        try manager.copyItem(at: candidate, to: staged)
        _ = try manager.replaceItemAt(
            currentApplication,
            withItemAt: staged,
            backupItemName: nil,
            options: [.usingNewMetadataOnly]
        )
        return currentApplication
    }

    private func fail(version: String, error: Error) {
        isInstalling = false
        onInstallFailed?(version, error.localizedDescription)
    }

    /// Compares numeric versions ("2.3.0" > "2.2.1").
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
