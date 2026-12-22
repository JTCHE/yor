import CraCore
import Testing

struct DesktopTipTests {
    @Test("The caps follow the keys held, and the shortcut sends the tip away", .bug("https://github.com/crabrowser/cra/issues/2154"))
    func keys() {
        var tip = DesktopTip(keys: "Ctrl+Shift+C", held: 1 | 8)
        #expect(tip.held == 1, "held as it shows, a repeat aside")
        // The engine tells Shift's press with or without Shift in the modifiers.
        tip.key(0x10, held: 1)
        #expect(tip.held == 5)
        tip.key(0x11, held: 5, up: true)
        #expect(tip.held == 4 && tip.fired == nil && tip.gone == nil)
        tip.key(0x11, held: 5)
        tip.key(0x43, held: 5)
        #expect(tip.fired == true && tip.held == 5)
        tip.key(0x43, held: 13)
        tip.key(0x11, held: 4, up: true)
        #expect(tip.fired == true && tip.gone == nil && tip.held == 5, "on its way out, nothing changes it")
    }

    @Test("Any other key takes it down", arguments: [(0x43, 1), (0x58, 5), (0x41, 0), (0x7A, 0)])
    func others(code: Int, held: Int) {
        var tip = DesktopTip(keys: "Ctrl+Shift+C")
        tip.key(code, held: held, up: true)
        #expect(tip.gone == nil, "a key let go is nothing")
        tip.key(code, held: held)
        #expect(tip.gone == true && tip.fired == nil)
    }

    @Test func aWindowLeftHoldsNoKey() {
        var tip = DesktopTip(keys: "Ctrl+1", held: 1)
        tip.left()
        #expect(tip.held == 0)
    }
}
