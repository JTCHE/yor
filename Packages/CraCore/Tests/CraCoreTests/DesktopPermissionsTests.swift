@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopPermissionsTests {
    private let one = UUID(), two = UUID()
    private func ask(_ id: Int, _ tab: UUID, _ kinds: UInt = 4) -> DesktopPermissions.Ask {
        .init(id: id, tab: tab, origin: "https://meet.example.com/", kinds: kinds)
    }

    @Test func asksForTheShownTabOneAtATime() {
        var all = DesktopPermissions()
        all.add(ask(1, one))
        all.add(ask(2, two))
        all.add(ask(3, one))
        #expect(all.asking(shownTab: one)?.id == 1)
        #expect(all.asking(shownTab: two)?.id == 2)
        #expect(all.asking(shownTab: nil) == nil)
        #expect(all.asking(shownTab: UUID()) == nil)
        let first = all.remove(1), again = all.remove(1)
        #expect(first && !again)
        #expect(all.asking(shownTab: one)?.id == 3)
    }

    @Test func theSameRequestAgainIsOne() {
        var all = DesktopPermissions()
        all.add(ask(1, one))
        all.add(ask(1, one, 2))
        #expect(all.asks == [ask(1, one, 2)])
    }

    @Test func saysItAsTheMacDoes() {
        let it = ask(1, one, 3)
        #expect(it.question == "Allow meet.example.com to access your camera, microphone?")
        #expect(it.message == "https://meet.example.com/ wants to use your camera and microphone")
        #expect(it.symbol == "camera.fill")
    }
}
