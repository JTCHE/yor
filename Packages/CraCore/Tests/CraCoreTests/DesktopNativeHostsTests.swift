import CraCore
import Foundation
import Testing

@Suite struct DesktopNativeHostsTests {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("hosts-\(UUID().uuidString)", isDirectory: true)
    var chrome: URL { root.appendingPathComponent("google-chrome/NativeMessagingHosts", isDirectory: true) }
    var chromium: URL { root.appendingPathComponent("chromium/NativeMessagingHosts", isDirectory: true) }
    var ours: URL { root.appendingPathComponent("ours", isDirectory: true) }

    private func write(_ text: String, _ name: String, in folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: folder.appendingPathComponent(name))
    }
    private func read(_ name: String) -> String? { try? String(contentsOf: ours.appendingPathComponent(name), encoding: .utf8) }
    private func link() -> [String] {
        DesktopNativeHosts.link(into: ours, from: [chrome.path, chromium.path], leftOut: DesktopNativeHosts.leftOut(localAgents: false))
    }

    @Test func chromesAndChromiumsFoldersAreLookedInFirst() {
        #expect(DesktopNativeHosts.folders(config: "/home/crab/.config").prefix(2) == ["/home/crab/.config/google-chrome/NativeMessagingHosts", "/home/crab/.config/chromium/NativeMessagingHosts"])
        #expect(DesktopNativeHosts.folders(config: "/c").contains("/etc/opt/chrome/native-messaging-hosts"))
    }

    @Test func aProgramsManifestIsLinkedFromTheFirstBrowserThatHasIt() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try write("chrome", "com.locker.json", in: chrome)
        try write("chromium", "com.locker.json", in: chromium)
        try write("chromium", "com.kelp.json", in: chromium)
        try write("no", "README", in: chrome)
        #expect(link() == ["com.locker.json", "com.kelp.json"])
        #expect(read("com.locker.json") == "chrome" && read("com.kelp.json") == "chromium" && read("README") == nil)
        // Rewritten by its program, then gone with it.
        try write("newer", "com.locker.json", in: chrome)
        #expect(read("com.locker.json") == "newer")
        try FileManager.default.removeItem(at: chrome.appendingPathComponent("com.locker.json"))
        try FileManager.default.removeItem(at: chromium.appendingPathComponent("com.kelp.json"))
        #expect(link() == ["com.locker.json"])
        #expect(read("com.locker.json") == "chromium" && read("com.kelp.json") == nil)
    }

    @Test func thePersonsOwnManifestStaysAndComesFirst() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try write("mine", "com.locker.json", in: ours)
        try write("chrome", "com.locker.json", in: chrome)
        #expect(link().isEmpty)
        #expect(read("com.locker.json") == "mine")
    }

    @Test func theProgramsThatDriveTheBrowserAreLeftOut() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try write("a", "com.openai.codexextension.json", in: chrome)
        try write("a", KnownNativeHosts.claudeCode.fileName, in: chrome)
        #expect(link().isEmpty)
        #expect(!DesktopNativeHosts.leftOut(localAgents: true).contains(KnownNativeHosts.claudeCode.fileName))
    }

    @Test func aLinkToAProgramThatIsGoneIsPassedOver() throws {
        defer { try? FileManager.default.removeItem(at: root) }
        try write("chromium", "com.locker.json", in: chromium)
        try FileManager.default.createDirectory(at: chrome, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: chrome.appendingPathComponent("com.locker.json"), withDestinationURL: root.appendingPathComponent("gone"))
        #expect(link() == ["com.locker.json"])
        #expect(read("com.locker.json") == "chromium")
    }
}
