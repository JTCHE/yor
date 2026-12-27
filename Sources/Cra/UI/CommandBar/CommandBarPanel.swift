import AppKit

/// Borderless floating panel that can take keyboard focus.
final class CommandBarPanel: InWindowPanel {
    /// The panel lost the keys: tells `finish` which window holds them, which decides whether the bar
    /// closes (#551) and where the keys go (#429). A click says at once, so a click on the bar's own
    /// window still closes the bar and focuses its page before the click lands; anything else (⌘`, the Window menu) is read once AppKit has handed the keys over.
    /// `owns` is true for the bar's window and the windows that belong to it (its page, its Peek).
    @MainActor
    func keysWent(owns: @escaping (NSWindow) -> Bool, finish: @escaping (CommandBarClosing.KeyHolder) -> Void) {
        func holder(_ w: NSWindow?) -> CommandBarClosing.KeyHolder {
            guard let w, w !== self else { return .none }
            var x: NSWindow? = w
            while let c = x {
                if owns(c) { return .barsWindow }
                x = c.parent
            }
            return .otherWindow
        }
        let event = NSApp.currentEvent
        if let event, [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type), let clicked = event.window {
            finish(holder(clicked))
            return
        }
        DispatchQueue.main.async {
            finish(!NSApp.isActive ? .none : NSApp.otherAppsPanelHasKeys ? .otherAppsPanel : holder(NSApp.keyWindow))
        }
    }

    /// Another app came to the front with the bar open (#551): the bar waits at the normal level, right over its own
    /// window, so the app in front covers it as it covers that window. At the floating level it stayed over the other
    /// app (Discord, nyx). Ordered over its window as well: a window that isn't a child of it goes in front of every
    /// window at its new level, the other app's too.
    func waitsBehindOtherApps(over window: NSWindow?) {
        level = .normal
        guard let window, window.isVisible else { return }
        order(.above, relativeTo: window.windowNumber)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// ⌥⌘⌫ deletes the selected visited page, as Arc's Delete Suggestion (#779). The field editor never turns it into a
    /// command (⌘⌫ and ⌥⌫ are its own), so the panel takes it as it arrives; on any other row it does nothing.
    override func sendEvent(_ event: NSEvent) {
        if takesHostedKey(event) { return }
        super.sendEvent(event)
    }

    /// Drawn in the browser window (#1927), the panel's keys come through the window's sendEvent, which asks here.
    override func takesHostedKey(_ event: NSEvent) -> Bool {
        guard event.type == .keyDown, SuggestionDeletion.isShortcut(keyCode: event.keyCode, modifiers: event.modifierFlags.rawValue),
              let bar = content as? CommandBarView else { return false }
        bar.deleteSelectedSuggestion()
        return true
    }

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 680, height: 60),
                   styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .floating
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isMovableByWindowBackground = false
        animationBehavior = .utilityWindow
        collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
    }
}

extension NSApplication {
    /// Another app's floating panel has the keyboard over Cra, still the active app (CommandBarClosing, #2793).
    var otherAppsPanelHasKeys: Bool {
        CommandBarClosing.otherAppsPanelHasKeys(craActive: isActive, keyWindowHasKeys: keyWindow?.isKeyWindow)
    }
}
