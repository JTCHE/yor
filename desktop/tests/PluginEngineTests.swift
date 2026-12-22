import Foundation

/// What the shell's plugin engine (desktop/shell/PluginEngine.swift) promises in place of the Mac's sandboxed process; run by
/// Tests/LiveFolderPluginProcessTests.swift's main (scripts/test-desktop-plugins.sh).
enum PluginEngineTests {
    static func run() throws {
        let origin = try LiveFolderSessionOrigin("https://example.test")
        func invoke(_ body: String, timeout: TimeInterval = 5, answer: String = "", fetched: () -> Void = {}) throws -> String {
            String(decoding: try LiveFolderPluginProcess.invoke(executable: URL(fileURLWithPath: "/none"), script: "return {run(input) { \(body) }};", method: "run",
                input: Data(#"{"a": "é\u2028"}"#.utf8), origins: [origin], timeout: timeout) { request in
                    fetched()
                    return LiveFolderPluginResponse(status: 200, url: request.url, body: answer)
                }, as: UTF8.self)
        }
        func refused(_ body: String, timeout: TimeInterval = 5, _ why: String) {
            do { _ = try invoke(body, timeout: timeout) } catch LiveFolderPluginError.executionFailed { return } catch { fatalError("\(why): \(error)") }
            fatalError(why)
        }
        let globals = try invoke("return Object.getOwnPropertyNames(globalThis).filter(n => /^(std|os|bjson|require|process|print|console|Worker|XMLHttpRequest|fetch|WebSocket|load|loadFile|scriptArgs)$/.test(n))")
        precondition(globals == "[]", "no way out but the session: \(globals)")
        let given = try invoke("return input.a")
        precondition(given == "\"é\u{2028}\"")
        let text = "a\u{0}\u{1F331}\"\\\n"
        let body = try JSONDecoder().decode([String].self, from: Data(invoke("return [cra.session.fetch('https://example.test/').body]", answer: text).utf8))
        precondition(body == [text])
        refused("try { cra.session.fetch('https://evil.test/') } catch (e) {} return []", "a request that may not be made ends the plugin, caught or not")
        refused("for (;;) { try { for (;;) {} } catch (e) {} }", timeout: 0.3, "a loop that catches everything ends too")
        refused("/(a+)+$/.test('a'.repeat(40) + 'b'); return []", timeout: 0.3, "and a regular expression that never does")
        for body in ["const f = () => f(); f()", "const a = []; for (;;) a.push('x'.repeat(1e6) + a.length)", "return undefined", "return Promise.resolve([])"] {
            do { _ = try invoke(body); fatalError("\(body) succeeded") } catch is LiveFolderPluginError {}
        }
        // Many at once, on a queue's threads and their small stacks, as LiveFolderPluginStore runs them.
        DispatchQueue.concurrentPerform(iterations: 32) { n in
            precondition(try! invoke("let s = 0; for (let i = 0; i < 1e5; i++) s += i; return JSON.parse(JSON.stringify([s, \(n)]))") == "[4999950000,\(n)]")
        }
        print("The shell's plugin engine: ok")
    }
}
