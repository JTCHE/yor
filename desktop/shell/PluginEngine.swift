#if !canImport(Darwin)
import CraCore
import Foundation
import PluginEngine

/// CraCore's, which the Mac runs in a process of its own, CraPluginHost: here QuickJS runs the script on the calling thread. It
/// has no way to files or the network; each session request comes through here, and is held to the same rules.
enum LiveFolderPluginProcess {
    private final class Call {
        var session: LiveFolderPluginSession
        let fetch: (LiveFolderPluginRequest) throws -> LiveFolderPluginResponse
        /// Why the plugin was stopped.
        var stopped: Error?
        init(origins: [LiveFolderSessionOrigin], fetch: @escaping (LiveFolderPluginRequest) throws -> LiveFolderPluginResponse) {
            (session, self.fetch) = (LiveFolderPluginSession(origins: origins), fetch)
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

    static func invoke(executable: URL, script: String, method: String, input: Data, origins: [LiveFolderSessionOrigin], timeout: TimeInterval = 30,
                       fetch: (LiveFolderPluginRequest) throws -> LiveFolderPluginResponse) throws -> Data {
        try withoutActuallyEscaping(fetch) { fetch in
            let call = Call(origins: origins, fetch: fetch)
            var text: UnsafeMutablePointer<CChar>?, state: UnsafeMutablePointer<CChar>?
            let end = cra_plugin_run(script, method, String(decoding: input, as: UTF8.self), timeout, { context, request in
                guard let context, let request else { return nil }
                return Unmanaged<Call>.fromOpaque(context).takeUnretainedValue().answer(String(cString: request))
            }, Unmanaged.passUnretained(call).toOpaque(), &text, &state)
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
