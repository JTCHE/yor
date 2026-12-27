import CraCore
import Foundation

/// The panes on screen (ShellView's paneLayout, PaneToolbarView's bars): told while there are several, a page shows its bar,
/// or a tab is dragged over them. A page alone fills the interface's card by itself.
struct PanesState: Encodable {
    struct Pane: Encodable {
        var id: UUID
        var title: String
        var frame: DesktopSplit.Frame
        var focused: Bool
        /// No page yet: Add Split View's.
        var empty: Bool
        /// The interface draws it: no page of the engine's.
        var easel: Bool?
        /// Its whole address, for its tip.
        var url: String?
        /// Its whole address, when a click edits it in place.
        var edit: String?
        /// Its address's own menu.
        var addressMenu: [[MenuRow]]?
        var bar: DesktopPaneBar?
        /// It hides until it is needed, and the page has its room.
        var floats: Bool?
        /// Dragged by its bar: its place is the room.
        var lifted: Bool?
        /// Its Split View Options.
        var options: [[MenuRow]]
    }
    struct Region: Encodable { var frame: DesktopSplit.Frame; var label: String?; var sideways: Bool? }
    var panes: [Pane]
    /// The pinned extensions on the bars.
    var pins: [DesktopExtensions.Tile]
    var dividers: [DesktopSplit.Divider]
    /// How far past its gap each is grabbed.
    var grab = Double(SplitPaneLayout.Constants.handleHitOutset)
    var pill: Double
    var pillHover: Double
    /// Arc's ring round the focused pane, and its glow on a dark space.
    var ring: String?
    var ringed: UUID?
    var glow: Bool
    /// The room a drop would open, or the pane it would take the place of.
    var region: Region?
    var replaces: UUID?
}

/// The panes just told go to their places over 0.2 s (PageSplitDrop's room, a divider's double click), told once: `n` is
/// its number. Any other change of place is at once.
struct PaneSlide: Encodable {
    var n = 0
    var curve: [Double]
    static let lasts = 0.25
    static let drop = SplitPaneLayout.Constants.dropSlotCurve, even = [0.2, 0.85, 0.25, 1]
}

/// A row of a menu the shell makes: what `action` does is up to who opened it.
struct MenuRow: Encodable {
    var action: String
    var title: String
    var on: Bool?
    var off: Bool?
    var under: [MenuRow]?
    var keys: String?
    /// A layout's picture: how many panes each of its lines has, and whether they are side by side.
    var layout: Layout?

    struct Layout: Encodable { var lines: [Int]; var across: Bool }
}

/// What the engine says of a loaded page besides its address and title.
struct PageNav: Equatable {
    var back = false, forward = false, loading = false
    var colour: String?
    /// When the load that runs began, in milliseconds since 1970 (LoadingIndicator.Clock).
    var since: Double?

    /// This, just told, after `before`.
    func after(_ before: PageNav?, now: Date = Date()) -> PageNav {
        var new = self
        new.colour = colour ?? before?.colour
        new.since = loading ? before?.since ?? (now.timeIntervalSince1970 * 1000).rounded() : nil
        return new
    }
}

extension Shell {
    /// The loading bar stays over a page whose load ended while it is still empty ([DesktopEmptyPage]). `ended`: when it did; nil when
    /// that is being asked already.
    func waitForDrawing(_ id: UUID, since: Double, ended: Date?) {
        guard id == store.selectedTabID, DesktopEmptyPage.waits(url: store.item(id)?.tab?.url ?? "") else { return }
        pageNavs[id]?.since = since
        guard let ended else { return }
        Task { @MainActor [weak self] in
            // This load's, not one that began since.
            @MainActor func mine() -> Bool { self?.pageNavs[id].map { !$0.loading && $0.since == since } == true }
            var answer: String? = "false"
            while mine(), DesktopEmptyPage.stillEmpty(answer: answer, waited: Date().timeIntervalSince(ended)) {
                self?.shared.ask(id, DesktopEmptyPage.drawn) { [weak self] said in
                    answer = said
                    if said != "false", self?.pageNavs[id].map({ !$0.loading && $0.since == since }) == true {
                        self?.pageNavs[id]?.since = nil
                        self?.shared.publish()
                    }
                }
                try? await Task.sleep(for: .seconds(DesktopEmptyPage.every))
            }
            guard mine() else { return }
            self?.pageNavs[id]?.since = nil
            self?.shared.publish()
        }
    }

    /// The split on screen as laid out: a page alone is a split of one.
    var split: DesktopSplit? {
        guard let selected = store.selectedTabID, let area = paneArea else { return nil }
        let split = store.splitContaining(selected)
        var data = split?.split ?? SplitData()
        if let drag = dividerDrag, drag.split == split?.id { data = drag.now }
        return DesktopSplit(ids: store.paneTabIDs(for: selected), data: data, area: area,
                            gap: PageMargin.splitGap(margin: store.settings.pageMargin, fillsWindow: appearance?.fills == true), grid: store.settings.splitGrid,
                            stacking: store.settings.splitStacks, limit: store.splitPaneLimit, drop: paneDrop).showing(paneMove?.move)
    }

    var loosePins: [DesktopExtensions.Tile]? {
        guard store.selectedTabID == nil, store.settings.showToolbar else { return nil }
        let pins = extensions.tiles.filter(\.pinned)
        return pins.isEmpty ? nil : pins
    }

    /// With the address in the sidebar: in its field while they leave the address its room, or in a grid over the favorites.
    var sidePins: SidePins? {
        guard !store.settings.showToolbar, sidebarVisible || floating.out, !store.isIncognito(space: store.focusedSpaceID) else { return nil }
        let pins = extensions.tiles.filter(\.pinned)
        return pins.isEmpty ? nil : SidePins(tiles: pins, grid: DesktopPinGrid(count: pins.count, sidebarWidth: sidebarWidth, narrow: appearance?.narrow == true))
    }

    var panesState: PanesState? {
        guard let split, let selected = store.selectedTabID, !homeShown || split.drop != nil || makesRoom else { return nil }
        let several = split.ids.count > 1
        guard several || hasBar(store.item(selected)) || split.drop != nil || makesRoom || sharing != nil else { return nil }
        let frames = split.frames, theme = store.focusedSpace.theme.resolved(systemDark: shownDark)
        let dark = SplitPaneLook.glowSpaceIsDark(shown: theme)
        let pins = extensions.tiles.filter(\.pinned), pinned = pins.map(\.id)
        var region: PanesState.Region?, replaces: UUID?
        if let drop = split.drop {
            if case .replace(let index) = drop { replaces = split.ids.indices.contains(index) ? split.ids[index] : nil }
            region = frames[DesktopSplit.regionID].map {
                .init(frame: $0, label: store.settings.splitStacks ? SplitDropProposal.label(for: drop, panes: split.ids.count, orientation: split.data.orientation) : nil,
                      sideways: split.regionSideways ? true : nil)
            }
        }
        let lifted = paneMove?.move.pane
        if let lifted, let frame = frames[lifted] {
            region = .init(frame: frame, label: store.settings.splitStacks ? paneMove.flatMap { drag in store.item(drag.split)?.split.flatMap(drag.move.label) } : nil)
        }
        return PanesState(panes: split.ids.compactMap { id in
            guard let item = store.item(id), let frame = frames[id] else { return nil }
            return .init(id: id, title: item.displayTitle, frame: frame, focused: id == selected, empty: item.isEmptyTab || isEasel(id) || id == lifted, easel: isEasel(id) ? true : nil, url: isEasel(id) ? nil : item.tab?.url, edit: isEasel(id) ? nil : editAddress(of: item), addressMenu: isEasel(id) ? nil : addressMenu(of: item, inSplit: several),
                         bar: several || hasBar(item) ? bar(of: item, focused: id == selected, inSplit: several, pinned: pinned) : nil,
                         floats: floatsWindowBar && !isDeveloper(item) && !isEasel(id) ? true : nil, lifted: id == lifted ? true : nil,
                         options: several ? options(of: id) : [])
        }, pins: pins, dividers: lifted == nil ? split.dividers : [], pill: SplitPaneLook.pillWhite(darkSpace: dark, hovered: false), pillHover: SplitPaneLook.pillWhite(darkSpace: dark, hovered: true),
           ring: sharing != nil ? TabSharing.css(dark: systemDark) : several || replaces != nil ? DesktopPalette.hex(store.focusedSpace.theme.shadedDark) : nil,
           ringed: sharing ?? replaces ?? (several ? selected : nil),
           glow: SplitPaneLook.glow(panes: split.ids.count, focused: true, fullscreen: false, darkSpace: dark) != nil, region: region, replaces: replaces)
    }

    private func bar(of item: SidebarItem, focused: Bool, inSplit: Bool, pinned: [String]) -> DesktopPaneBar {
        if isDeveloper(item) { return developerBar(of: item, focused: focused, inSplit: inSplit, pinned: pinned) }
        let nav = pageNavs[item.id] ?? PageNav(), url = item.tab?.url ?? ""
        // An easel's bar shows its name, and the colour EaselBrowser reports.
        let easel = isEasel(item.id)
        let host = easel ? item.displayTitle : AppSettings.siteKey(for: url).map(IDNDisplay.host) ?? SuggestionEngine.humanURL(url)
        return DesktopPaneBar(empty: item.isEmptyTab, inSplit: inSplit, sidebarVisible: sidebarVisible, focused: focused, back: nav.back, forward: nav.forward,
                              loading: nav.loading, pinned: pinned,
                              address: easel ? .init(host: host) : ToolbarAddressText.make(url: url, host: host, showsFullURL: store.settings.toolbarShowsFullURL),
                              colour: easel ? EaselTones(dark: shownDark).barColor : ToolbarColor.hex(reported: nav.colour, remembered: item.tab?.themeColor),
                              reader: shared.reader.button(item.id).shown(store.settings.showReaderButton), translate: easel ? nil : translateButton(item.id))
    }

    /// PaneToolbarView.addressMenu.
    private func addressMenu(of item: SidebarItem, inSplit: Bool) -> [[MenuRow]]? {
        guard item.tab?.url != nil, !item.isEmptyTab else { return nil }
        let normal = !isDeveloper(item)
        var last: [MenuRow] = []
        if normal { last.append(.init(action: "fullURL", title: store.settings.toolbarShowsFullURL ? L10n.tr("Hide Full URL") : L10n.tr("Show Full URL"))) }
        // The page's own bar, not a split pane's or the developer one: those never hide.
        if normal, !inSplit { last.append(.init(action: "autoHide", title: L10n.tr("Automatically Hide Toolbar"), on: store.settings.autoHideToolbar ? true : nil)) }
        return [[.init(action: "copyURL", title: L10n.tr("Copy URL"), keys: shortcut("copyURL")?.display), .init(action: "capturePage", title: L10n.tr("Capture…"), keys: shortcut("capturePage")?.display), .init(action: "captureFullPage", title: L10n.tr("Capture Full Page"), keys: shortcut("captureFullPage")?.display)],
                [.init(action: "manageExtensions", title: L10n.tr("Manage Extensions…"))], last + [.init(action: "toggleToolbar", title: L10n.tr("Hide Toolbar"), keys: shortcut("toggleToolbar")?.display)]]
    }

    /// PaneToolbarView.splitMenu.
    private func options(of id: UUID) -> [[MenuRow]] {
        guard let split = store.splitContaining(id) else { return [] }
        let n = split.children.count
        var menu: [[MenuRow]] = []
        if store.settings.splitStacks {
            let current = SplitLayoutPreset.current(ids: split.children, orientation: split.split?.orientation ?? .horizontal, stacks: split.split?.stacks)
            menu.append([MenuRow(action: "", title: L10n.tr("Layout"))] + SplitLayoutPreset.presets(panes: n).map {
                .init(action: "layout:\($0.rawValue)", title: $0.title(panes: n), on: $0 == current, layout: .init(lines: $0.lineCounts(panes: n), across: $0.orientation == .horizontal))
            })
        }
        var edits = [MenuRow(action: "separate", title: L10n.tr("Separate Tab from Split"))]
        switch SplitPaneSwap.menuEntry(pane: id, children: split.children) {
        case .swap(let other)?: edits.append(.init(action: "swap:\(other)", title: SplitPaneSwap.swapTitle))
        case .swapWith(let others)?:
            edits.append(.init(action: "", title: SplitPaneSwap.swapWithTitle, under: others.map { .init(action: "swap:\($0)", title: store.item($0)?.displayTitle ?? L10n.tr("Untitled")) }))
        case nil: break
        }
        edits.append(.init(action: "flip", title: L10n.tr("Flip Split View Orientation")))
        return menu + [edits, [.init(action: "copyLink", title: L10n.tr("Copy Link"))], [.init(action: "close", title: L10n.tr("Close this Split Pane"))]]
    }

    func run(split command: ShellCommand) -> Bool {
        switch command.do {
        case .paneArea:
            guard let x = command.x, let y = command.y, x >= 1, y >= 1 else { return false }
            paneArea = CGSize(width: x, height: y)
        case .pageNav:
            guard let id = command.id, store.item(id)?.isTab == true else { return false }
            let before = pageNavs[id]
            pageNavs[id] = PageNav(back: command.back == true, forward: command.forward == true, loading: command.on == true, colour: command.colour).after(before)
            if let since = before?.since, command.on != true { waitForDrawing(id, since: since, ended: before?.loading == true ? Date() : nil) }
            if let colour = command.colour { store.setThemeColor(id, colour) }
            shared.readerLoads(id, command.on == true)
        // `n`: the divider, `x`: how far from where the drag began; `title`: "drag", "end" or "even".
        case .divider: return divide(command)
        case .paneAct:
            guard let id = command.id, store.item(id)?.isTab == true, let name = command.title else { return false }
            return act(name, onPane: id)
        // The dragged tab `id` at (`x`, `y`) in the panes' area; nowhere once it leaves them.
        case .paneDrag:
            guard let x = command.x, let y = command.y, command.id != nil || command.url != nil else { closeRoom(); break }
            if let id = command.id { showBeforePress(id) }
            let drop = proposal(for: command.id, x: x, y: y)
            guard drop != paneDrop else { break }
            // Told first where the page is alone: it slides from there.
            if panesState == nil { makesRoom = true; shared.publish() }
            makesRoom = true
            slides(PaneSlide.drop)
            paneDrop = drop
        case .paneDrop:
            defer { (paneDrop, makesRoom) = (nil, false) }
            guard let id = command.id else { return dropOnPanes(link: command) }
            guard let split, let target = paneDrop else { closeRoom(); return false }
            swapped = nil
            // A tab of another space, on another profile, loads its page anew here.
            return moving([id], toSpace: store.focusedSpaceID) { [weak self] in
                guard let self else { return false }
                return SplitDropEdit.drop(.tab(id), at: target, panes: split.ids, splitOrientation: split.data.orientation, store: store, window: window) != nil
            }
        // The pane `id` dragged by its bar: `title` "lift" where it was pressed, "drag", "drop", "cancel"; none, all of it to (`x`, `y`).
        case .paneMove: return movePane(command)
        // The tab `id` let go on the middle of the row `url`, on its left half with `on`.
        case .combine:
            guard let id = command.id, let onto = command.url.flatMap(UUID.init), store.item(id)?.isTab == true, id != onto else { return false }
            return combine(id, onto: onto, leading: command.on == true)
        default: return false
        }
        return true
    }

    /// The press switched to the dragged tab: over the page the one from before it is shown again, to split with (PageSplitDrop.swapped).
    private func showBeforePress(_ id: UUID) {
        guard swapped == nil, let split, split.ids == [id], let before = tabBeforePress, before != id, store.item(before)?.isTab == true,
              !store.paneTabIDs(for: before).contains(id) else { return }
        swapped = id
        store.selectTab(before)
    }

    /// The drag left the page, or ended: the room closes, and the dragged tab is shown again.
    private func closeRoom() {
        if paneDrop != nil {
            slides(PaneSlide.drop)
            paneDrop = nil
        }
        if makesRoom {
            let closing = slide?.n
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(PaneSlide.lasts))
                if let self, self.paneDrop == nil, self.slide?.n == closing { self.makesRoom = false }
            }
        }
        guard let id = swapped else { return }
        swapped = nil
        if store.item(id)?.isTab == true { store.selectTab(id) }
    }

    private func movePane(_ command: ShellCommand) -> Bool {
        switch command.title {
        case "drop", "cancel":
            guard let drag = paneMove else { return false }
            paneMove = nil
            slides(PaneSlide.drop)
            if command.title == "drop", let data = store.item(drag.split)?.split, let result = drag.move.result(from: data) {
                store.rearrangeSplit(drag.split, children: result.children, layout: result.data)
            }
        case "drag":
            guard var drag = paneMove, let split, let x = command.x, let y = command.y else { return false }
            // The split changed under it: the move is off.
            guard store.item(drag.split)?.children == drag.move.children else { paneMove = nil; return false }
            guard drag.move.move(to: split.point(x, y)) else { break }
            slides(PaneSlide.drop)
            paneMove = drag
        default:
            guard let id = command.id, let split, split.ids.count > 1, let owner = store.splitContaining(id), let x = command.x, let y = command.y else { return false }
            let from = split.frames[id]
            guard let move = command.title == "lift" ? split.lifting(id, x: x, y: y) : from.flatMap({ split.lifting(id, x: $0.x + $0.width / 2, y: $0.y + 16) }) else { return false }
            paneMove = (owner.id, move)
            guard command.title != "lift" else { break }
            var over = command
            for title in ["drag", "drop"] { over.title = title; _ = movePane(over) }
        }
        return true
    }

    /// No `id`: a link.
    private func proposal(for id: UUID?, x: Double, y: Double) -> SplitDropProposal.Target? {
        guard let split else { return nil }
        if let id { guard store.item(id)?.isTab == true, !split.ids.contains(id) else { return nil } }
        return split.proposal(x: x, y: y, sidebarSide: sidebarVisible, sidebarOn: store.settings.sidebarSide, link: id == nil)
    }

    /// A link let go: in the room it opened, or in a new tab where no page shows (`PageSplitDrop.openInNewTab`).
    private func dropOnPanes(link command: ShellCommand) -> Bool {
        guard let tab = tab(of: command) else { closeRoom(); return false }
        guard let split else {
            guard store.selectedTabID == nil else { return false }
            store.createTab(url: tab.url, title: tab.title, select: true, window: window, fresh: true)
            return true
        }
        guard let target = paneDrop else { closeRoom(); return false }
        return SplitDropEdit.drop(.link(tab), at: target, panes: split.ids, splitOrientation: split.data.orientation, store: store, window: window) != nil
    }

    private func divide(_ command: ShellCommand) -> Bool {
        guard let id = store.selectedTabID.flatMap(store.splitContaining)?.id, var split else { return false }
        if command.title == "end" {
            if let drag = dividerDrag { write(drag.now, to: drag.split) }
            dividerDrag = nil
            return true
        }
        guard let n = command.n, split.dividers.indices.contains(n) else { return false }
        if command.title == "even" {
            guard let evened = split.dragging(n, by: nil) else { return false }
            slides(PaneSlide.even)
            write(evened.data, to: id)
            return true
        }
        // From where the drag began, so the snap doesn't hold the divider.
        if let start = dividerDrag?.start { split.data = start }
        guard let moved = split.dragging(n, by: command.x ?? 0) else { return false }
        dividerDrag = (id, split.data, moved.data)
        return true
    }

    private func slides(_ curve: [Double]) { slide = PaneSlide(n: (slide?.n ?? 0) + 1, curve: curve) }

    private func write(_ data: SplitData, to split: UUID) {
        guard let old = store.item(split)?.split else { return }
        if old.widthFactors != data.widthFactors { store.setSplitWidthFactors(split, data.widthFactors) }
        if old.grid != data.grid { store.setSplitGridFactors(split, data.grid) }
        if old.stacks != data.stacks { store.setSplitStacks(split, data.stacks) }
    }

    /// A pane's bar and its menu.
    func act(_ name: String, onPane id: UUID) -> Bool {
        let parts = name.split(separator: ":", maxSplits: 1).map(String.init)
        // Everything on a bar acts on its own pane, which takes the focus.
        if name != "close", store.selectedTabID != id { store.selectTab(id) }
        switch parts[0] {
        case "focus": break
        case "goBack", "goForward", "stop": order(name, id: id)
        case "reload": order(refreshesWithoutCache(id) ? "hardReload" : name, id: id)
        case "editURL", "copyURL", "addSplitView", "toggleSidebar", "capturePage", "captureFullPage", "manageExtensions", "toggleToolbar": perform(name)
        case "fullURL": store.settings.toolbarShowsFullURL.toggle()
        case "autoHide": store.settings.autoHideToolbar.toggle()
        case "sites": (siteControls, developerExtensions) = (true, false)
        case "reader": perform("readerMode")
        case "translate": showTranslate(id, field: false)
        case "extension" where parts.count == 2: shared.publish(); order("runExtension", text: parts[1])
        case "close": closePane(id)
        case "separate": separate(id)
        case "flip": if let split = store.splitContaining(id) { store.flipSplitOrientation(split.id) }
        case "copyLink": perform("copyURL")
        case "swap": if parts.count == 2, let other = UUID(uuidString: parts[1]) { store.swapSplitPanes(id, other) }
        case "layout":
            // MainWindowController.applySplitLayout.
            guard parts.count == 2, let preset = SplitLayoutPreset(rawValue: parts[1]), let split = store.splitContaining(id) else { return false }
            if split.split?.orientation != preset.orientation { store.flipSplitOrientation(split.id) }
            store.setSplitWidthFactors(split.id, [:])
            store.setSplitGridFactors(split.id, nil)
            store.setSplitStacks(split.id, preset.stacks(split.children, main: id))
        default: return act(developer: parts[0], parts.count == 2 ? parts[1] : nil, onPane: id)
        }
        return true
    }

    // MARK: The commands (MainWindowController's of the same names)

    static let splitCommands: Set<String> = [
        "addSplitView", "addRightSplit", "addBottomSplit", "closeSplitPane", "separateFromSplit", "expandSplitPane", "flipSplitOrientation",
        "nextSplitPane", "previousSplitPane", "focusPaneLeft", "focusPaneRight", "focusPaneUp", "focusPaneDown",
    ]

    /// Whether the command was one of the split's.
    func perform(split id: String, current: UUID?) -> Bool {
        let split = current.flatMap(store.splitContaining), panes = current.map(store.paneTabIDs) ?? []
        switch id {
        case "addSplitView": addPane()
        case "addRightSplit": addPane(on: .right)
        case "addBottomSplit": addPane(on: .bottom)
        case "closeSplitPane": if let current { closePane(current) }
        case "separateFromSplit": if let current { separate(current) }
        case "expandSplitPane":
            if let split, let current { store.setSplitWidthFactors(split.id, SplitPaneLayout.expanding(current, in: panes).mapValues(Double.init)) }
        case "flipSplitOrientation": if let split { store.flipSplitOrientation(split.id) }
        case "nextSplitPane", "previousSplitPane":
            guard panes.count > 1, let at = current.flatMap(panes.firstIndex) else { break }
            store.selectTab(panes[(at + (id == "nextSplitPane" ? 1 : panes.count - 1)) % panes.count])
        default:
            if let direction = SplitPaneFocus.Direction(action: id) {
                if let current, let next = self.split?.neighbor(of: current, direction, recent: store.recentlyShownTabs(window: store.activeWindowID)) { store.selectTab(next) }
            } else if id.hasPrefix("splitPane"), let n = Int(id.dropFirst(9)) {
                if panes.indices.contains(n - 1) { store.selectTab(panes[n - 1]) }
            } else { return false }
        }
        return true
    }

    private func addPane() {
        guard let current = store.selectedTabID else { return openBar(.newTab) }
        guard store.paneTabIDs(for: current).count < store.splitPaneLimit else { return toast(L10n.tr("Cannot Add New Pane")) }
        guard store.addEmptyPane(nextTo: current, placement: .end) != nil else { return }
        openBar(.editURL)
    }

    private func addPane(on side: SplitDropProposal.Side) {
        guard let current = store.selectedTabID else { return openBar(.newTab) }
        guard let split, let index = split.ids.firstIndex(of: current),
              let target = SplitDropProposal.beside(index, on: side, ids: split.ids, orientation: split.data.orientation, paneLimit: split.limit,
                                                    stacking: split.canStack, lines: split.lines),
              SplitDropEdit.drop(.link(.init(url: "", title: "")), at: target, panes: split.ids, splitOrientation: split.data.orientation, store: store, window: nil) != nil
        else { return toast(L10n.tr("Cannot Add New Pane")) }
        openBar(.editURL)
    }

    func closePane(_ id: UUID) {
        guard store.splitContaining(id) != nil else { return close(id) }
        if store.item(id)?.isEmptyTab == true || store.isPinned(id) { archive(id) } else { close(id) }
    }

    func separate(_ id: UUID) {
        guard store.splitContaining(id) != nil else { return }
        store.separateFromSplit(id)
        store.selectTab(id)
    }

    /// The bar went without a pick: Add Split View's empty pane goes with it.
    func barClosed() {
        if little != nil { return littleBarClosed() }
        homeBarClosed()
        developerBarClosed()
        let pane = barEmptyPane
        barEmptyPane = nil
        let still = pane.map { store.item($0)?.isEmptyTab == true && store.splitContaining($0) != nil } ?? false
        if let pane = EmptyPaneBar.paneToClose(openedFor: pane, closing: commandBar.closing, stillEmpty: still) { closePane(pane) }
    }

    func showPicked(_ id: UUID) {
        let empty = store.selectedTab?.isEmptyTab == true ? store.selectedTabID : nil
        let sameProfile = empty.map { store.profileDirectoryName(item: $0) == store.profileDirectoryName(item: id) } ?? false
        switch SplitPanePick.of(picked: id, emptyPane: empty, panes: empty.map { store.paneTabIDs(for: $0) } ?? [], sameProfile: sameProfile) {
        case .switchTo: store.selectTab(id)
        case .selectPane(let empty):
            store.selectTab(id)
            closePane(empty)
        case .join(let empty): fill(empty, with: id)
        }
    }

    private func fill(_ empty: UUID, with id: UUID) {
        guard let split = store.splitContaining(empty), let index = split.children.firstIndex(of: empty) else { return store.selectTab(id) }
        let stacks = split.split?.stacks
        store.addToSplit(split.id, tabID: id, at: index, replacing: empty)
        guard let joined = store.splitContaining(empty), let pane = store.paneID(for: id, in: joined) else { return store.selectTab(id) }
        store.selectTab(pane)
        closePane(empty)
        if let stacks { store.setSplitStacks(split.id, stacks.replacing(empty, with: pane)) }
    }

    /// A row's page beside the one shown: the bar's Alt+Return, a sidebar tab's or a link's Open in Split View.
    func openInSplit(tab id: UUID) -> Bool {
        guard let current = store.selectedTabID, current != id, store.item(current)?.isEmptyTab == false else { return false }
        if store.paneTabIDs(for: current).contains(id) {
            store.selectTab(id)
            return true
        }
        guard store.paneTabIDs(for: current).count < store.splitPaneLimit else {
            toast(L10n.tr("Cannot Add New Pane"))
            return true
        }
        let split = store.splitContaining(current).map { sp in store.addToSplit(sp.id, tabID: id, at: nil); return store.item(sp.id) }
            ?? store.createSplit(with: [current, id], at: current)
        store.selectTab(split.flatMap { store.paneID(for: id, in: $0) } ?? id)
        return true
    }

    func openInSplit(url: String, from id: UUID?) -> Bool {
        guard let id = id ?? store.selectedTabID, store.item(id)?.isEmptyTab == false else { return false }
        if store.openLinkInSplit(url, from: id) == nil { toast(L10n.tr("Cannot Add New Pane")) }
        return true
    }
}

/// The pinned extensions in the sidebar.
struct SidePins: Encodable {
    var tiles: [DesktopExtensions.Tile]
    /// None in the address's own field.
    var grid: DesktopPinGrid?
}
