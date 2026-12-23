#if !canImport(Darwin)
import CraCore
import Foundation
import PluginEngine

/// CraCore's, which the Mac runs in a process of its own, YorPluginHost: so does Linux (desktop/plugin-host), with QuickJS. Without
/// that program, as on Windows, the plugins that come with the browser run on the calling thread, and no other does. A script has no
/// way to files or the network; each session request comes through here, and is held to the same rules.
enum LiveFolderPluginProcess {
    /// Whether a plugin runs apart, so that one from elsewhere may be added.
    static func runsApart(_ host: URL) -> Bool {
        #if os(Linux)
        FileManager.default.isExecutableFile(atPath: host.path)
        #else
        false
        #endif
    }

    /// The scripts that come with the browser, by which one that may run in it is known.
    private static let own: Set<String> = {
        let folder = Bundle.main.resourceURL!.appendingPathComponent("live-folder-plugins", isDirectory: true)
        let each = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return Set(LiveFolderPluginCatalog(directories: each).packages.map(\.script))
    }()

    private final class Call {
        var session: LiveFolderPluginSession
        let fetch: (LiveFolderPluginRequest) throws -> LiveFolderPluginResponse
        /// Why the plugin was stopped.
        var stopped: Error?
        init(origins: [LiveFolderSessionOrigin], posts: [String], fetch: @escaping (LiveFolderPluginRequest) throws -> LiveFolderPluginResponse) {
            (session, self.fetch) = (LiveFolderPluginSession(origins: origins, posts: posts), fetch)
        }
        func answer(_ request: String) -> UnsafeMutablePointer<CChar>? {
            do {
                // JSON: no NUL in it.
                let json = try session.answer(fetch(session.request(request)))
                guard let text = malloc(json.count + 1)?.assumingMemoryBound(to: CChar.self) else { return nil }
                json.withUnsafeBytes { _ = memcpy(text, $0.baseAddress!, json.count) }
                text[json.count] = 0
                return text
            } catch {
                stopped = error
                return nil
            }
        }
    }

    static func invoke(executable: URL, script: String, method: String, input: Data, origins: [LiveFolderSessionOrigin], posts: [String] = [], timeout: TimeInterval = 30,
                       fetch: (LiveFolderPluginRequest) throws -> LiveFolderPluginResponse) throws -> Data {
        let apart = runsApart(executable)
        guard apart || method == "run" || own.contains(script) else { throw LiveFolderPluginError.executionFailed(L10n.tr("Added plugins don’t run on this system")) }
        return try withoutActuallyEscaping(fetch) { fetch in
            let call = Call(origins: origins, posts: posts, fetch: fetch)
            var text: UnsafeMutablePointer<CChar>?, state: UnsafeMutablePointer<CChar>?
            let answers: CraPluginFetch = { context, request in
                guard let context, let request else { return nil }
                return Unmanaged<Call>.fromOpaque(context).takeUnretainedValue().answer(String(cString: request))
            }
            let context = Unmanaged.passUnretained(call).toOpaque(), given = String(decoding: input, as: UTF8.self)
            let end = apart ? cra_plugin_run_apart(executable.path, script, method, given, timeout, answers, context, &text, &state)
                : cra_plugin_run(script, method, given, timeout, answers, context, &text, &state)
            defer {
                free(text)
                free(state)
            }
            let said = text.map { String(cString: $0) }
            switch end {
            case CraPluginDone: return Data((said ?? "").utf8)
            case CraPluginStopped: throw call.stopped ?? LiveFolderPluginError.executionFailed(L10n.tr("Plugin stopped before returning a result (crash or timeout)"))
            default:
                let carried = state.flatMap { try? JSONSerialization.jsonObject(with: Data(String(cString: $0).utf8)) } as? [String: String]
                throw LiveFolderPluginError.pluginFailed(said ?? L10n.tr("Plugin failed"), carried ?? [:])
            }
        }
    }
}

extension QuickActionInvocation {
    /// CraCore's, on this engine.
    func resolve(executable: URL, timeout: TimeInterval = 0.25) -> String? {
        resolve { script, input in
            try LiveFolderPluginProcess.invoke(executable: executable, script: script, method: "run", input: input, origins: [], timeout: timeout,
                                               fetch: { _ in throw LiveFolderPluginError.executionFailed(L10n.tr("Quick Actions cannot fetch")) })
        }
    }
}
#endif
