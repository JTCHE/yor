#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// The Peeks of one Windows or Linux window: one per tab (PeekPresence), each a page of its own over the tab it came
/// from. The engine finds the link it grows from and takes its picture as it goes; the interface moves the card. Places
/// are from the window's top left.
public struct DesktopPeeks: Equatable, Sendable {
    public enum Phase: String, Codable, Sendable {
        /// Waiting for the link it grows from.
        case finding
        case opening, shown
        /// Its second close came: the engine takes its picture and looks for its link again.
        case asking
        case leaving
        /// Gone from the screen, while its page is asked "Leave site?".
        case away
    }

    public struct Peek: Equatable, Sendable, Identifiable {
        public var id: UUID
        /// The tab it waits on.
        public var source: UUID
        public var url: String
        public var title = ""
        /// Shift+Ctrl+T brought it back: it grows from the pointer.
        public var reopened: Bool
        /// A page of the Library's archive: only Close and Expand are beside it, and it goes to the space on screen.
        public var fromLibrary = false
        public fileprivate(set) var phase = Phase.finding
        /// Where it grew from; nil for the whole area.
        public fileprivate(set) var origin: CGRect?
        public fileprivate(set) var fromLink = false
        /// Its tab's page, the pointer and the seconds since a button went down, as it was asked for.
        fileprivate var page = CGRect.zero
        fileprivate var pointer: CGPoint?
        fileprivate var age = TimeInterval.infinity
        /// Where it closes to; nil for the whole area.
        public fileprivate(set) var target: CGRect?
        public fileprivate(set) var hold: PeekCloseHold?
        /// Goes up with each pill, so an old one's end doesn't end the next.
        public fileprivate(set) var holds = 0
        public var escapes = PeekEscapePresses()
        /// Its page uses the camera or the microphone.
        public var capturing = false

        /// Its page stayed: it grows back out of the pointer (PeekCloseQuestion.returnSource).
        fileprivate var returns = false

        public var isClosing: Bool { phase == .asking || phase == .leaving || phase == .away }
    }

    public private(set) var all: [Peek] = []

    public init() {}

    public subscript(id: UUID) -> Peek? {
        get { all.first { $0.id == id } }
        set {
            guard let at = all.firstIndex(where: { $0.id == id }) else { return }
            if let newValue { all[at] = newValue } else { all.remove(at: at) }
        }
    }

    /// A Peek over `source`, in place of the one it had.
    public mutating func open(_ url: String, from source: UUID, reopened: Bool = false, id: UUID = UUID()) -> Peek {
        all.removeAll { $0.source == source }
        let peek = Peek(id: id, source: source, url: url, reopened: reopened)
        all.append(peek)
        return peek
    }

    /// The Peek on screen with these tabs.
    public func shown(over panes: [UUID]) -> Peek? {
        all.first { $0.phase != .away && PeekPresence.of(peekFrom: $0.source, onScreen: panes, tabExists: true) == .shown }
    }

    /// Those whose tab is gone go with it, and those off screen land or are over: neither moves out of sight.
    public mutating func settle(onScreen panes: [UUID], exists: (UUID) -> Bool) {
        let now = all.compactMap { peek -> Peek? in
            switch PeekPresence.of(peekFrom: peek.source, onScreen: panes, tabExists: exists(peek.source)) {
            case .shown: return peek
            case .dropped: return nil
            case .parked:
                if peek.isClosing { return nil }
                var parked = peek
                (parked.phase, parked.hold) = (.shown, nil)
                return parked
            }
        }
        if now != all { all = now }
    }

    /// The page whose icon the tab `source` wears [PeekBadgeIcon]: its Peek's, waiting on it too.
    public func badge(of source: UUID) -> String? { all.first { $0.source == source }?.url }

    /// Its source tab's page is gone (a pinned tab's Ctrl+W keeps its row).
    public mutating func drop(from source: UUID) { all.removeAll { $0.source == source } }

    /// Where its tab's `page` is (the window, for one brought back) and the `pointer`, `age` seconds after a button went
    /// down. The script that finds the link in the page; nil when there is none to look for, and it grows at once.
    public mutating func looks(_ id: UUID, in page: CGRect, pointer: CGPoint, age: TimeInterval) -> String? {
        guard var peek = self[id], peek.phase == .finding else { return nil }
        (peek.page, peek.pointer, peek.age) = (page, pointer, age)
        self[id] = peek
        if peek.returns {
            grows(id, from: .click(Self.flipped(PeekCloseQuestion.returnSource(pointer: pointer, area: page))))
            return nil
        }
        if peek.reopened || page.isEmpty {
            grows(id, from: peek.reopened ? PeekLayout.reopenOrigin(pointer: Self.flipped(pointer), in: Self.flipped(page)) : nil)
            return nil
        }
        return PeekLayout.sourceScript(pointer: page.contains(pointer)
            ? CGPoint(x: (pointer.x - page.minX) / page.width, y: (pointer.y - page.minY) / page.height) : nil)
    }

    /// What that script said (JSON; nil: nothing in time): the link, else the click, else the whole area.
    public mutating func found(_ id: UUID, _ answer: String?) {
        guard let peek = self[id] else { return }
        let page = Self.flipped(peek.page)
        var link: CGRect?
        if case .found(let rect) = Self.read(answer, in: page) { link = rect }
        grows(id, from: PeekLayout.origin(link: link, pointer: peek.pointer.map(Self.flipped), sinceMouseDown: peek.age, page: page))
    }

    private mutating func grows(_ id: UUID, from origin: PeekLayout.Origin?) {
        guard var peek = self[id], peek.phase == .finding else { return }
        peek.phase = .opening
        peek.origin = (origin?.rect).map(Self.flipped)
        if case .link = origin { peek.fromLink = true }
        self[id] = peek
    }

    /// PeekSource.answer, `page` and the rect with y going up.
    private static func read(_ answer: String?, in page: CGRect) -> PeekLayout.SourceAnswer {
        guard let answer, let value = try? JSONSerialization.jsonObject(with: Data(answer.utf8), options: .fragmentsAllowed) else { return .noAnswer }
        guard let rect = value as? [String: Any] else { return value is NSNull ? .gone : .noAnswer }
        return PeekLayout.fraction(fromScript: rect).flatMap { PeekLayout.source(fraction: $0, in: page) }.map(PeekLayout.SourceAnswer.found) ?? .gone
    }

    /// PeekLayout's y goes up, the desktop's down.
    private static func flipped(_ r: CGRect) -> CGRect { CGRect(x: r.minX, y: -r.maxY, width: r.width, height: r.height) }
    private static func flipped(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x, y: -p.y) }

    public mutating func landed(_ id: UUID) {
        if self[id]?.phase == .opening { self[id]?.phase = .shown }
    }

    public enum Close: Equatable, Sendable {
        /// Close shows the Confirm pill, for this long.
        case holds(TimeInterval)
        case asks
        /// Never seen: it goes at once.
        case drops
        case nothing
    }

    /// LittleWindowController.attemptPeekClose.
    public mutating func close(_ id: UUID, by attempt: PeekCloseAttempt) -> Close {
        guard var peek = self[id], !peek.isClosing else { return .nothing }
        peek.hold = PeekCloseHold.after(attempt, holding: peek.hold, capturingMedia: peek.capturing)
        if let hold = peek.hold {
            peek.holds += 1
            self[id] = peek
            return .holds(hold.timeout)
        }
        if peek.phase == .finding {
            self[id] = nil
            return .drops
        }
        peek.phase = .asking
        self[id] = peek
        return .asks
    }

    /// The pill `n` gave up waiting.
    public mutating func holdEnds(_ id: UUID, _ n: Int) {
        if self[id]?.holds == n { self[id]?.hold = nil }
    }

    /// Finds its link again, as it closes.
    public func again(_ id: UUID) -> String {
        PeekLayout.sourceAgainScript(near: self[id].flatMap { peek in
            peek.origin.flatMap { PeekLayout.fraction(of: Self.flipped($0), in: Self.flipped(peek.page)) }
        })
    }

    /// Where its link is now, by that script, in its tab's `page` (a click it grew from is where it was).
    public mutating func leaves(_ id: UUID, _ answer: String?, page: CGRect) {
        guard var peek = self[id], peek.phase == .asking else { return }
        peek.phase = .leaving
        if let origin = peek.origin {
            let stored = Self.flipped(origin)
            switch PeekLayout.closeTarget(peek.fromLink ? Self.read(answer, in: Self.flipped(page)) : .found(stored), stored: stored, area: .zero) {
            case .link(let rect): peek.target = Self.flipped(rect)
            case .area: peek.target = nil
            }
        }
        self[id] = peek
    }

    /// Its card has gone, or should have by now. True: its page is asked whether it lets go (PeekCloseQuestion.asks).
    public mutating func gone(_ id: UUID) -> Bool {
        guard let peek = self[id], peek.phase == .asking || peek.phase == .leaving else { return false }
        self[id]?.phase = .away
        return true
    }

    /// Its page stayed: it comes back as it was.
    public mutating func comesBack(_ id: UUID) {
        guard var peek = self[id], peek.phase == .away else { return }
        (peek.phase, peek.origin, peek.target, peek.fromLink, peek.returns, peek.escapes) = (.finding, nil, nil, false, true, .init())
        self[id] = peek
    }

    /// Whether the page the engine is about to make, or the link just clicked, peeks.
    /// `held`: the click's keys, as cra_shell_key has them, `age` seconds ago (-1: no click in the page).
    public static func opens(_ url: String, from page: String, shiftClick: Bool, newTab: Bool, held: Int, age: TimeInterval,
                             fromPinned: Bool, settings: AppSettings) -> Bool {
        var keys: KeyChord.Modifiers = []
        if held & 1 != 0 { keys.insert(.command) }
        if held & 2 != 0 { keys.insert(.option) }
        if held & 4 != 0 { keys.insert(.shift) }
        if newTab, PeekPage.clickAsksForTab(clickModifiers: keys.rawValue, clickAge: age) { return false }
        return PeekTrigger.opens(url, from: page, shiftClick: shiftClick, newTab: newTab, fromPinned: fromPinned, settings: settings)
    }

    // MARK: What the interface draws, as `desktop/ui/src/peek.json`

    struct Look: Encodable {
        struct Button: Encodable { var lift, scale, shadow, radius: Double }
        var widthFraction, verticalInset, corner, bar: Double
        var shadowRadius, shadowOpacity: Double
        var button: [Double]
        var buttonGap, buttonTop, buttonPitch: Double
        var pageAlpha, pageInset, dismissInset: Double
        /// Milliseconds: from, for.
        var fade, buttons, closeFade: [Double]
        /// The open's spring, how long it runs and how far its height is behind.
        var open: [Double]
        var openFor, heightLag: Double
        var closeScale, closeToArea, closeButtons, lead: Double
        /// The fade that stands in for both with Reduce Motion on (PeekLayout.stillMoment).
        var still: Double
        var easeOut, close: [Double]
        /// Stiffness and damping.
        var back, comeBack, hover, press, pill: [Double]
        var rest, hovered, pressed, hoveredPressed: Button
        var shadowDrop, keyPress: Double
        var pop: [Double]
        var holdFill: String
        var holdText: String
        var holdSize, holdSpacing, holdPadding: Double
        var swipe: Swipe
    }

    /// The card under two fingers [PeekSwipe]: `slop` and `sideways` tell a swipe to the right, `tug` and `scale` how the card
    /// follows it, `shrink` and `grow` its buttons; `settle` its way back, and `travel` and `away` that into its link.
    struct Swipe: Encodable {
        var slop, sideways, tug, scale, shrink, grow, settle: Double
        var curve: [Double]
        var travel, away: Double
    }

    public static var json: String {
        typealias P = PeekLayout
        func ms(_ s: Double) -> Double { (s * 1000).rounded() }
        func curve(_ c: P.Curve) -> [Double] { [c.x1, c.y1, c.x2, c.y2] }
        func spring(_ s: PeekControlLook.Spring) -> [Double] { [s.stiffness, s.damping].map { ($0 * 1000).rounded() / 1000 } }
        func button(_ hovered: Bool, _ pressed: Bool) -> Look.Button {
            let l = PeekControlLook.of(hovered: hovered, pressed: pressed)
            return .init(lift: Double(l.lift), scale: Double(l.scale), shadow: l.shadowOpacity, radius: Double(l.shadowRadius))
        }
        let look = Look(
            widthFraction: Double(P.widthFraction), verticalInset: Double(P.verticalInset), corner: Double(P.cornerRadius), bar: Double(P.barHeight),
            shadowRadius: Double(P.shadowRadius), shadowOpacity: Double((P.shadowOpacity * 100).rounded()) / 100,
            button: [Double(P.buttonSize.width), Double(P.buttonSize.height)], buttonGap: Double(P.buttonGap), buttonTop: Double(P.buttonTop), buttonPitch: Double(P.buttonPitch),
            pageAlpha: Double(P.pageAlpha), pageInset: Double(P.pageInset), dismissInset: Double(P.dismissInset),
            fade: [0, ms(P.openFadeDuration)], buttons: [ms(P.openButtonsDelay), ms(P.openButtonsDuration)], closeFade: [ms(P.closeFadeDelay), ms(P.closeFadeDuration)],
            open: spring(P.openSpring), openFor: ms(P.openMotionDuration), heightLag: ms(P.openHeightLag),
            closeScale: ms(P.closeScaleDuration), closeToArea: ms(P.closeToAreaDuration), closeButtons: ms(P.closeButtonsDuration), lead: 30, still: ms(Design.Motion.fade),
            easeOut: curve(.easeOut), close: curve(.close),
            back: spring(P.backdropSpring), comeBack: spring(P.backdropReturnSpring), hover: spring(PeekControlLook.hoverSpring), press: spring(PeekControlLook.pressSpring),
            pill: spring(PeekCloseHold.spring),
            rest: button(false, false), hovered: button(true, false), pressed: button(false, true), hoveredPressed: button(true, true),
            shadowDrop: Double(PeekControlLook.shadowDrop), keyPress: ms(PeekControlLook.keyPressHold),
            pop: [P.expandPopScale, ms(P.expandPopDuration), ms(P.expandPopPeak)],
            holdFill: DesktopPalette.css(PeekCloseHold.fill), holdText: PeekCloseHold.text, holdSize: Double(PeekCloseHold.textSize),
            holdSpacing: Double(PeekCloseHold.spacing), holdPadding: Double(PeekCloseHold.padding),
            swipe: .init(slop: Double(PeekSwipe.slop), sideways: Double(PeekSwipe.sideways), tug: Double(PeekSwipe.tugPerPoint), scale: Double(PeekSwipe.scalePerTug),
                         shrink: Double(PeekSwipe.columnShrinkShift), grow: Double(PeekSwipe.columnGrowShift), settle: ms(PeekSwipe.settleDuration),
                         curve: curve(PeekSwipe.settleCurve).map { ($0 * 10000).rounded() / 10000 }, travel: ms(P.originTravelDuration), away: ms(P.originCloseDuration)))
        return encoded(look)
    }

    /// Moments of an open and of both closes, which the interface's tests compare its own to: seconds, then the card's
    /// x, y, width and height, its opacity and its buttons'. `swiped`: the tug, then the card and the top left of its buttons.
    public static var samples: String {
        struct Samples: Encodable { var area, card, link: [Double]; var buttons: [[Double]]; var opening, closing, toArea, stillOpening, stillClosing: [[Double]]; var pop: [[Double]]; var swiped, swipedClosing, settling: [[Double]] }
        let height = 776.0, area = CGRect(x: 338, y: 0, width: 942, height: height), card = PeekLayout.card(in: area), link = CGRect(x: 420, y: 500, width: 90, height: 24)
        func n(_ v: Double) -> Double { (v * 1000).rounded() / 1000 }
        func down(_ r: CGRect) -> [Double] { [r.minX, height - r.maxY, r.width, r.height].map { n(Double($0)) } }
        func at(_ t: Double, _ m: PeekLayout.Moment) -> [Double] { [t] + down(m.frame) + [n(m.cardOpacity), n(m.buttonsOpacity)] }
        let rest = PeekLayout.Moment(frame: card, sourceOpacity: 0, buttonsOpacity: 1), times = [0, 0.02, 0.05, 0.08, 0.12, 0.15, 0.2, 0.238, 0.3, 0.37]
        let column = PeekLayout.buttons(beside: card).dropFirst().reduce(PeekLayout.buttons(beside: card)[0]) { $0.union($1) }
        func pulled(_ tug: Double) -> PeekLayout.Moment { PeekSwipe.moment(card: card, column: column, tug: CGFloat(tug)) }
        func corner(_ m: PeekLayout.Moment) -> [Double] { m.column.map { [n(Double($0.minX)), n(height - Double($0.maxY))] } ?? [] }
        return encoded(Samples(area: down(area), card: down(card), link: down(link), buttons: PeekLayout.buttons(beside: card).map(down),
                               opening: times.map { at($0, PeekLayout.opening(from: link, to: card, at: $0)) },
                               closing: times.map { at($0, PeekLayout.closing(from: rest, to: .link(link), swiped: false, at: $0)) },
                               toArea: times.map { at($0, PeekLayout.closing(from: rest, to: .area(area), swiped: false, at: $0)) },
                               stillOpening: times.map { at($0, PeekLayout.opening(from: link, to: card, at: $0, reduceMotion: true)) },
                               stillClosing: times.map { at($0, PeekLayout.closing(from: rest, to: .link(link), swiped: false, at: $0, reduceMotion: true)) },
                               pop: times.map { [$0, n(PeekLayout.expandPop(at: $0))] },
                               swiped: [-40, -10, 0, 9.6, 36].map { [$0] + down(pulled($0).frame) + corner(pulled($0)) },
                               swipedClosing: times.map { at($0, PeekLayout.closing(from: pulled(9.6), to: .link(link), swiped: true, at: $0)) },
                               settling: times.map { [$0, n(Double(PeekSwipe.settling(from: 36, at: $0)))] }))
    }

    private static func encoded(_ value: some Encodable) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes, .prettyPrinted]
        return (try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) + "\n" } ?? ""
    }
}
