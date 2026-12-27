import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopSpaceCreationTests {
    private let origin = UUID()
    private var page: DesktopSpaceCreation { .init(draft: .init(theme: SpaceColorPresets.newSpaceTheme(index: 2), profile: nil), origin: origin) }

    @Test func createSpaceWaitsForAName() {
        var page = page
        let steps: [DesktopSpaceCreation.Step] = [.create, .name("  "), .create, .name(" Work "), .create, .name("Play"), .create]
        #expect(steps.map { page.run($0) } == [false, true, false, true, true, false, false])
        #expect(page.making && page.draft.createdTitle == "Work")
    }

    @Test func eachRowChangesTheDraft() {
        var page = page
        let profile = UUID(), theme = SpaceColorPresets.newSpaceTheme(index: 4)
        #expect(!page.draft.themeChosen)
        let steps: [DesktopSpaceCreation.Step] = [.icon(.emoji("🌱"), tinted: true), .theme(theme), .profile(profile), .engine("kagi.com")]
        #expect(steps.allSatisfy { page.run($0) } && !page.tinted)
        #expect(page.draft.icon == .emoji("🌱") && page.draft.theme == theme && page.draft.themeChosen)
        #expect(page.draft.profile == profile && page.draft.searchEngine == "kagi.com")
        _ = page.run(.icon(.image(Data([1])), tinted: true))
        #expect(page.tinted)
    }

    @Test func anotherSpaceCancelsItUntilCreateSpaceIsPressed() {
        var page = page
        #expect(page.left(for: origin) == nil)
        #expect(page.left(for: UUID()) == .cancels)
        _ = page.run(.name("Work"))
        _ = page.run(.create)
        #expect(page.left(for: origin) == nil)
        #expect(page.left(for: UUID()) == .makes)
    }

    /// Arc's own: #A3164B on a pink #B8718A sidebar.
    @Test func createSpaceIsAFullShadeOfTheTheme() {
        let pink = DesktopSpaceCreation.button(RGB(0xB8 / 255.0, 0x71 / 255.0, 0x8A / 255.0), dark: false), arc = RGB(0xA3 / 255.0, 0x16 / 255.0, 0x4B / 255.0)
        #expect(abs(pink.r - arc.r) < 0.04 && abs(pink.g - arc.g) < 0.06 && abs(pink.b - arc.b) < 0.04)
        #expect(DesktopSpaceCreation.button(RGB(0.5, 0.5, 0.5), dark: true) == RGB(0.92, 0.92, 0.92))
        #expect(DesktopSpaceCreation.button(RGB(0.5, 0.5, 0.5), dark: false) == RGB(0.12, 0.12, 0.12))
    }

    @Test func thePageHasTheMacsMeasuresAndMotion() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appending(path: "desktop/ui/src/newSpace.json"), json = DesktopSpaceCreation.json
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try json.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == json)
        let read = try #require(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        let frames = try #require(read["frames"] as? [[Double]])
        #expect(frames.first == [0, 0, 1, 40, 1, 0.5, 40, 0, -1])
        #expect(frames.last?[7] == 0)
    }
}
