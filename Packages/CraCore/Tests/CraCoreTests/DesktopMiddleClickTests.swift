import CraCore
import Testing

struct DesktopMiddleClickTests {
    @Test func aKeptTabIsNeverTakenAway() {
        #expect(DesktopMiddleClick.on(kept: true, open: true) == .unload)
        #expect(DesktopMiddleClick.on(kept: true, open: false) == .nothing)
        #expect(DesktopMiddleClick.on(kept: false, open: true) == .close && DesktopMiddleClick.on(kept: false, open: false) == .close)
    }
}
