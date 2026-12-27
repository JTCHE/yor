import CraCore
import Foundation

/// The captures of a page (the Mac's CaptureOverlay, PageCommands and PortraitCapturePopover): the engine takes and keeps the
/// pictures by number (cra_desktop/capture.cc), and the interface cuts and frames them.
struct CaptureState: Encodable {
    struct Row: Encodable { var action, title: String }
    var page: UUID
    /// Its number, which what is drawn goes back under.
    var n: Int
    /// The page's picture, chrome://yor/capture/<shot>.png, and its size in pixels.
    var shot: Int
    var size: [Double]
    /// What a click takes, in the picture's pixels; the image taken at once.
    var element, lift: [Double]?
    var rows: [[Row]]
    var dark: Bool
    /// Save to Library has kept it: what is drawn on it goes there too.
    var kept: Bool
    /// Edit: what is drawn over the capture, as an easel's.
    var editor: EaselState?
}

struct PortraitState: Encodable {
    var page: UUID
    var n: Int
    var shot: Int
    var size: [Double]
    var look: DesktopPortrait.Look
}

extension Shell {
    static let captureCommands: Set<String> = ["capturePage", "captureFullPage", "capturePortrait", "share"]

    var captureState: CaptureState? {
        guard let capture, capture.page == shownPage, let shot = capture.shot else { return nil }
        return .init(page: capture.page, n: capture.turn, shot: shot, size: [Double(capture.size.width), Double(capture.size.height)],
                     element: capture.element.map(Self.box), lift: capture.lift.map(Self.box),
                     rows: DesktopCapture.rows(easels: shared.easelList.map { .init(id: $0.id, title: $0.isUntitled ? "" : $0.title) }, inLibrary: capturedFile != nil).map { $0.map { .init(action: Self.name($0.item), title: $0.title) } },
                     dark: shownDark, kept: capturedFile != nil, editor: captureEditorState)
    }

    var portraitState: PortraitState? {
        guard let portrait, portrait.page == shownPage, let shot = portrait.shot else { return nil }
        return .init(page: portrait.page, n: portrait.turn, shot: shot, size: [Double(portrait.size.width), Double(portrait.size.height)], look: portrait.look)
    }

    private static func box(_ r: CGRect) -> [Double] { [r.minX, r.minY, r.width, r.height].map(Double.init) }
    private static func name(_ item: CaptureMenuLayout.Item) -> String {
        switch item {
        case .copy: "copy"
        case .save: "save"
        case .retake: "retake"
        case .edit: "edit"
        case .newEasel: "newEasel"
        case .easel(let id): "easel:\(id.uuidString)"
        case .library: "library"
        case .message: ""
        }
    }

    func perform(capture id: String) {
        guard let page = shownPage else { return }
        switch id {
        case "share": sharePage()
        case "captureFullPage":
            toast(L10n.tr("Capture in Progress"))
            fullCapture = shared.nextCapture()
            shared.order("capturePage", id: page, title: "full", n: fullCapture, in: window)
        case "capturePortrait":
            let open = portrait != nil
            endPortrait()
            guard !open else { return }
            let site = pageNavs[page]?.colour ?? store.item(page)?.tab?.themeColor
            let turn = shared.nextCapture()
            portrait = DesktopPortrait(page: page, turn: turn, choices: Self.portraitChoices, site: site)
            shared.order("capturePage", id: page, title: "view", n: turn, in: window)
        default:
            // The shortcut again closes it.
            let open = capture?.page == page
            endCapture()
            if !open { startCapture(of: page) }
        }
    }

    private func startCapture(of page: UUID, lift: CGRect? = nil) {
        capture = DesktopCapture(page: page, turn: shared.nextCapture())
        capture?.lift = lift
        takePicture()
    }

    private func takePicture() {
        guard let page = capture?.page else { return }
        let n = shared.nextCapture()
        if capture?.takes(n) == true { shared.order("capturePage", id: page, title: "view", n: n, in: window) }
    }

    func endCapture() {
        guard let old = capture else { return }
        capture = nil
        capturedFile = nil
        dropCaptureEditor()
        for n in [old.shot, old.turn] { if let n { order("dropCapture", n: n) } }
        if old.shot != nil, old.page == shownPage { order("focusPage") }
    }

    func endPortrait() {
        guard let old = portrait else { return }
        portrait = nil
        order("dropCapture", n: old.turn)
    }

    /// From the interface, `title` done in the mode `n`; then the engine's answers.
    func run(capture command: ShellCommand) -> Bool {
        switch command.do {
        case .capture: return act(inCapture: command)
        case .portrait:
            guard let title = command.title, portrait?.turn == command.n else { return false }
            if title == "close" { endPortrait() } else {
                guard portrait?.pick(title, x: command.x) == true, let choices = portrait?.choices else { return false }
                for (key, value) in choices.stored { UserDefaults.standard.set(value, forKey: key) }
            }
        case .captured: return captured(command)
        case .captureDrawn:
            guard let n = command.n, let title = command.title else { return false }
            guard command.on == true else {
                toast(L10n.tr("Capture Failed"))
                return true
            }
            if title == "save" { return save(capture: n) }
            if title == "portrait" { fullCapture = n }
            order("copyCapture", n: n)
        case .captureKept:
            guard let n = command.n else { return false }
            let whole = fullCapture == n, kept = command.on == true
            if whole {
                fullCapture = nil
                if kept, command.title != "save" { shutter() }
            }
            if command.title == "save" {
                if !kept { toast(L10n.tr("Failed to Save Capture")) }
            } else { toast(kept ? L10n.tr("Screenshot Copied to Clipboard") : L10n.tr("Capture Failed"), saves: kept && whole ? n : nil) }
        case .captureImage:
            guard let page = command.id, page == shownPage, let x = command.x, let y = command.y else { return false }
            endCapture()
            // Where it is first: the picture is taken with the menu gone.
            shared.ask(page, "JSON.stringify(\(ContentCapture.imageRectScript(x: x, y: y)))") { [weak self] answer in
                guard let self, self.capture == nil, page == self.shownPage, let rect = DesktopCapture.image(answer) else { return }
                self.startCapture(of: page, lift: rect)
            }
        default: return false
        }
        return true
    }

    private func act(inCapture command: ShellCommand) -> Bool {
        // The toast's.
        if command.title == "keep" { return command.n.map(save(capture:)) ?? false }
        guard let page = capture?.page, capture?.turn == command.n else { return false }
        switch command.title {
        case "point":
            guard let x = command.x, let y = command.y else { return false }
            if let at = capture?.points(at: CGPoint(x: x, y: y), deeper: command.on == true) { probe(page, at) }
        case "out": _ = capture?.points(at: nil, deeper: false)
        case "wheel":
            guard let x = command.x, let y = command.y else { return false }
            // As a wheel there, which another site's frame scrolls with too.
            let turn = [x, y, command.width ?? 0, command.height ?? 0].map { "\($0)" }.joined(separator: " ")
            shared.tellEngine("captureWheel", id: page, text: turn, title: shared.awaits { [weak self] _ in self?.takePicture() })
            // Smooth scrolling keeps the page moving after the last turn.
            captureSettles += 1
            let settle = captureSettles
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(250))
                if let self, self.captureSettles == settle { self.takePicture() }
            }
        case "retake":
            endCapture()
            startCapture(of: page)
        case "close": endCapture()
        default: return act(onCapture: command, of: page)
        }
        return true
    }

    private func probe(_ page: UUID, _ at: CGPoint) {
        let turn = capture?.turn
        shared.ask(page, "JSON.stringify(\(ContentCapture.pickerScript(x: at.x, y: at.y)))") { [weak self] answer in
            guard let self, self.capture?.turn == turn else { return }
            if let next = self.capture?.answered(answer) { self.probe(page, next) }
        }
    }

    private func captured(_ command: ShellCommand) -> Bool {
        guard let n = command.n else { return false }
        let taken = command.on == true, size = CGSize(width: command.x ?? 0, height: command.y ?? 0)
        if n == fullCapture {
            guard taken else {
                fullCapture = nil
                toast(L10n.tr("Capture Failed"))
                return true
            }
            order("copyCapture", n: n)
            return true
        }
        if n == portrait?.turn {
            guard taken else {
                portrait = nil
                toast(L10n.tr("Capture Failed"))
                return true
            }
            portrait?.shot = n
            portrait?.size = size
            return true
        }
        switch capture?.came(n, taken: taken, size: size) ?? .ignored {
        case .ignored: order("dropCapture", n: n)
        case .failed:
            capture = nil
            toast(L10n.tr("Capture Failed"))
        case .shown(let drops, let again):
            if let drops {
                order("dropCapture", n: drops)
                if let page = capture?.page, let at = capture?.asks() { probe(page, at) }
            } else if capture?.shot == n { order("focusInterface") }
            if again { takePicture() }
        }
        return true
    }

    private func save(capture n: Int) -> Bool {
        shared.order("saveCapture", text: L10n.tr("Save Capture Image"), title: DesktopCapture.fileName(Date()), n: n, in: window)
        return true
    }

    private static var portraitChoices: PortraitCapture.Choices {
        typealias C = PortraitCapture.Choices
        let stored = [C.backgroundKey, C.colorPositionKey, C.hidesWatermarkKey].compactMap { key in UserDefaults.standard.object(forKey: key).map { (key, $0) } }
        return C(stored: Dictionary(uniqueKeysWithValues: stored))
    }

    // MARK: Share…

    /// Windows has a panel of its own for it; Linux none, and gets the link's two ways out.
    private func sharePage() {
        share(page: shownURL, title: littlePage != nil ? littleTitle : shownPeek?.title ?? shownPage.flatMap(store.item)?.displayTitle ?? "")
    }

    /// What "Copied Current URL" can do with the address [ShinyToast.Action.share].
    static let sharing: String = {
        #if os(Windows)
        "panel"
        #else
        "menu"
        #endif
    }()

    func toastCopied(_ url: String, title: String) { toast(L10n.tr("Copied Current URL"), shares: .init(page: nil, title: title, url: url)) }

    func share(page url: String, title: String) {
        guard !url.isEmpty else { return }
        #if os(Windows)
        shared.order("sharePage", text: url, title: title, in: window)
        #else
        shares = .init(page: shownPage, title: title, url: url)
        #endif
    }

    struct Sharing: Equatable { var page: UUID?; var title, url: String }

    var sharesState: UUID? { shares.flatMap { $0.page == shownPage ? $0.page : nil } }

    func run(share command: ShellCommand) -> Bool {
        // From the toast's button, whose menu is under it.
        let fromToast = command.title?.hasPrefix("toast.") == true, title = fromToast ? command.title.map { String($0.dropFirst(6)) } : command.title
        guard let sharing = fromToast ? toastShares : shares else { return false }
        if !fromToast { shares = nil }
        switch title {
        case "panel" where fromToast: shared.order("sharePage", text: sharing.url, title: sharing.title, in: window)
        case "copy":
            order("copy", text: sharing.url)
            toastCopied(sharing.url, title: sharing.title)
        case "mail": if let mail = PageShare.mail(title: sharing.title, url: sharing.url) { order("mail", text: mail) }
        case "close": break
        default: return false
        }
        return true
    }
}
