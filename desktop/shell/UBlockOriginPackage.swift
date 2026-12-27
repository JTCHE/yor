import CraCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// uBlock Origin's current signed package, from its own releases, for the profiles it is shared with (UBlockOriginInstall.package, #2521).
@MainActor
enum UBlockOriginPackage {
    /// The releases' copy's; a test's stand-in for it, with the package it installs (CRA_UBLOCK_PACKAGE).
    static var id: String { ProcessInfo.processInfo.environment["CRA_UBLOCK_ID"] ?? UBlockOrigin.extensionID }

    /// The profiles that ask at the same time wait for the same one.
    private static var waiting: [(String?) -> Void] = []

    private nonisolated static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        c.urlCache = nil
        c.timeoutIntervalForRequest = 60
        return URLSession(configuration: c)
    }()

    /// The file and how many profiles are still putting it in.
    private static var kept: (folder: URL, uses: Int)?

    /// Where it is; nil: it didn't come. `used` once the profile has it.
    static func fetch(_ done: @escaping (String?) -> Void) {
        if let file = ProcessInfo.processInfo.environment["CRA_UBLOCK_PACKAGE"] { return done(file) }
        waiting.append(done)
        guard waiting.count == 1 else { return }
        Task {
            let folder = await download()
            let asked = waiting
            waiting = []
            if let folder { kept = (folder, (kept?.uses ?? 0) + asked.count) }
            asked.forEach { $0(folder?.appendingPathComponent(name).path) }
        }
    }

    static func used() {
        guard let now = kept else { return }
        kept?.uses -= 1
        guard now.uses <= 1 else { return }
        kept = nil
        try? FileManager.default.removeItem(at: now.folder)
    }

    private nonisolated static let name = "ublock-origin.crx"

    private nonisolated static func download() async -> URL? {
        guard let manifest = await get(UBlockOrigin.updateManifest), let place = DesktopUBlockOrigin.package(updateManifest: String(decoding: manifest, as: UTF8.self)),
              let package = await get(place), DesktopUBlockOrigin.isPackage(package) else { return nil }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("yor-" + UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try package.write(to: folder.appendingPathComponent(name))
            return folder
        } catch { return nil }
    }

    private nonisolated static func get(_ url: URL) async -> Data? {
        await withCheckedContinuation { answer in
            session.dataTask(with: url) { data, response, _ in
                let came = (response as? HTTPURLResponse).map { (200..<300).contains($0.statusCode) } == true && (data?.count ?? .max) <= DesktopUBlockOrigin.maxBytes
                answer.resume(returning: came ? data : nil)
            }.resume()
        }
    }
}
