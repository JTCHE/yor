import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopSidebarLookTests {
    @Test func theInterfaceHangsWhatTheMacHangs() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appending(path: "desktop/ui/src/hangs.json"), json = DesktopSidebarLook.json
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try json.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == json)
        #expect(try JSONSerialization.jsonObject(with: Data(json.utf8)) is [String: Any])
    }

    @Test func theLoadingBarHasTheMacsNumbers() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appending(path: "desktop/ui/src/loading.json"), json = DesktopLoadingLook.json
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try json.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == json)
        #expect(try JSONSerialization.jsonObject(with: Data(json.utf8)) is [String: Any])
    }

    @Test func theAddressPanelsHaveTheMacsNumbers() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appending(path: "desktop/ui/src/address.json"), json = DesktopAddressLook.json
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try json.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == json)
        #expect(try JSONSerialization.jsonObject(with: Data(json.utf8)) is [String: Any])
    }
}
