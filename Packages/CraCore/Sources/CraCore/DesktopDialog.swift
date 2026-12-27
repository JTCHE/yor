import Foundation

/// Arc's confirmation sheet (UI/Windows/AppDialog.swift) on Windows and Linux: what one says, and the Mac's measures for it.
/// The interface draws it over the window in DialogPalette's colours.
public struct DesktopDialog: Equatable, Sendable {
    public enum Icon: String, Codable, Sendable { case mark, application, extensionInstall, envelope, passwordKey, archive, site, none }

    public var title: String
    public var message: String
    public var heading: String?
    public var lines: [ExtensionInstallAsk.Permission]
    public var actions: DialogActions
    public var icon: Icon
    /// The extension's, a PNG in base64.
    public var picture: String?
    /// The text its field opens with, all of it selected; nil without one.
    public var input: String?
    /// What an empty field shows.
    public var placeholder: String?
    public var requiresInput: Bool
    /// What is typed isn't shown.
    public var secret: Bool?
    /// A second field under it, with their labels: a site's name and address. Then nothing typed is fine.
    public var address: Address?
    public struct Address: Encodable, Equatable, Sendable {
        public var value: String
        /// Shown in the empty name and address.
        public var hints = [L10n.tr("Optional"), "example.com"]
        public var labels = [L10n.tr("Name"), L10n.tr("URL")]
    }
    /// A box under the message that keeps it from asking again.
    public var suppression: String?
    /// A name in the title and the message that stands out in bold.
    public var strong: String?
    /// From the card's side to its text.
    public var inset: Double
    /// How long the default button stays off.
    public var holds: TimeInterval
    /// Space over the content, the message or box, the field and the buttons.
    public var top: Double
    public var messageSpacing: Double
    public var inputSpacing: Double
    public var buttonSpacing: Double
    public var width: Double
    /// How far the buttons reach past the text, each side.
    public var buttonOutset: Double

    public init(title: String, message: String = "", heading: String? = nil, lines: [ExtensionInstallAsk.Permission] = [], actions: [DialogAction] = [DialogAction(L10n.tr("OK"))],
                icon: Icon = .mark, picture: String? = nil, input: String? = nil, placeholder: String? = nil, requiresInput: Bool = false, holds: TimeInterval = 0,
                top: Double = 38.5, messageSpacing: Double = 16, inputSpacing: Double = 18, buttonSpacing: Double = 38,
                width: Double = 450, buttonOutset: Double = 10.5, suppression: String? = nil, strong: String? = nil, inset: Double = 38.5) {
        self.title = title
        self.message = message
        self.heading = heading
        self.lines = lines
        self.actions = DialogActions(actions)
        self.icon = icon
        self.picture = picture
        self.input = input
        self.placeholder = placeholder
        self.requiresInput = requiresInput
        self.holds = holds
        self.top = top
        self.messageSpacing = messageSpacing
        self.inputSpacing = inputSpacing
        self.buttonSpacing = buttonSpacing
        self.width = width
        self.buttonOutset = buttonOutset
        self.suppression = suppression
        self.strong = strong
        self.inset = inset
    }

    /// ExtensionInstallPrompts.sheet.
    public static func install(_ ask: ExtensionInstallAsk, picture: String?) -> DesktopDialog {
        let text = ExtensionInstallDialogText(ask), boxed = text.heading != nil
        return .init(title: text.title, message: text.message ?? "", heading: text.heading, lines: text.lines,
                     actions: [DialogAction(ExtensionInstallDialogText.accept), .cancel], icon: .extensionInstall, picture: picture,
                     holds: ExtensionInstallDialogText.acceptDelay, messageSpacing: boxed ? 8.5 : 8, buttonSpacing: boxed ? 23.5 : 15)
    }

    /// ExtensionsMenu.confirmRemove, with the one profile there is.
    public static func removeExtension(_ name: String) -> DesktopDialog {
        .init(title: L10n.tr("Remove “\(name)”?"), message: ExtensionRemoval.message(isShared: false, isCraCopy: false, profileCount: 1),
              actions: [DialogAction(L10n.tr("Remove"), role: .destructive), .cancel])
    }

    /// PluginsPane.add: what a live folder plugin may read, which is what the person trusts it with.
    public static func addPlugin(_ manifest: LiveFolderPluginManifest) -> DesktopDialog {
        let sites = manifest.sessionOrigins.map { "• " + $0 } + (manifest.sessionSetting == nil ? [] : [L10n.tr("• The address you enter when you add its folder")])
        let message = sites.isEmpty ? L10n.tr("This plugin doesn’t use your browser session. It can’t read files or reach the network.")
            : L10n.tr("This plugin can load pages from these sites signed in as you, with the profile of the Space its folder is in, and can send what it reads to any of them:\n\n\(sites.joined(separator: "\n"))\n\nOnly add plugins from people you trust.")
        return .init(title: L10n.tr("Add “\(manifest.name)”?"), message: message, actions: [DialogAction(L10n.tr("Add Plugin")), .cancel])
    }

    public static func removePlugin(_ name: String) -> DesktopDialog {
        .init(title: L10n.tr("Remove “\(name)”?"), message: L10n.tr("The plugin will move to the Trash. Its existing folders and tabs will stay in the sidebar."),
              actions: [DialogAction(L10n.tr("Remove Plugin"), role: .destructive), .cancel])
    }

    /// AppDelegate.confirmDeleteSpace.
    public static func deleteSpace(_ title: String) -> DesktopDialog {
        .init(title: L10n.tr("Delete your “\(title)” Space?"), message: L10n.tr("This will archive all the tabs and folders inside it."),
              actions: [DialogAction(L10n.tr("Delete"), role: .destructive), .cancel])
    }

    /// AppDialog.archiveClearing.
    public static let clearArchive = DesktopDialog(title: L10n.tr("Are you sure you’d like to Clear Archive?"), message: L10n.tr("This action is permanent."),
                                                   actions: [DialogAction(L10n.tr("Clear Archive"), role: .destructive), .cancel], icon: .archive)

    /// PerformancePane.confirmClear.
    public static let clearPerformance = DesktopDialog(title: L10n.tr("Clear the performance recording?"), message: L10n.tr("This session's numbers are deleted."),
                                                       actions: [DialogAction(L10n.tr("Clear"), role: .destructive), .cancel])

    /// The same, for the only one.
    public static let lastSpace = DesktopDialog(title: L10n.tr("You need at least one space."))

    /// AppDelegate.offerGraphicsRelaunch: it comes up by itself, so a Return meant for the page must not restart Cra.
    public static var graphics: DesktopDialog {
        var dialog = DesktopDialog(title: L10n.tr("Graphics are running slowly."), message: L10n.tr("Relaunch Cra to fix it."), icon: .application)
        dialog.actions = DialogActions([DialogAction(L10n.tr("Relaunch")), DialogAction(L10n.tr("Not Now"), role: .cancel)], needsClick: true)
        return dialog
    }

    /// MainWindowController.showRenameTabDialog.
    public static func renameTab(_ name: String) -> DesktopDialog {
        .init(title: TabRenameDialog.title, actions: TabRenameDialog.actions, icon: .none, input: name, top: 54.5, inputSpacing: 24, buttonSpacing: 21.5)
    }

    /// SidebarMenus.picked: the header made of the picked tabs.
    public static var newHeader: DesktopDialog {
        .init(title: L10n.tr("New Tab Header"), actions: [DialogAction(L10n.tr("Create")), .cancel], input: "", placeholder: L10n.tr("Header name"), requiresInput: true)
    }

    /// A download's Rename…: its name without its ending, which stays.
    public static func renameFile(_ name: String) -> DesktopDialog {
        .init(title: L10n.tr("Rename “\(name)”"), actions: TabRenameDialog.actions, icon: .none, input: (name as NSString).deletingPathExtension, requiresInput: true,
              top: 54.5, inputSpacing: 24, buttonSpacing: 21.5)
    }

    /// MainWindowController.showRenameSpaceDialog.
    public static func renameSpace(_ name: String) -> DesktopDialog {
        .init(title: SpaceRenameDialog.title(name), actions: SpaceRenameDialog.actions, icon: .none, input: name, requiresInput: true,
              top: 54.5, inputSpacing: 24, buttonSpacing: 21.5)
    }

    /// PageCommands.installApp's sheet. `icon`: the site's, a PNG in base64.
    public static func installApp(_ name: String, icon: String?) -> DesktopDialog {
        .init(title: L10n.tr("Install Page as App"), message: L10n.tr("It opens in a window of its own, with its own icon in your computer’s menu of apps."),
              actions: [DialogAction(L10n.tr("Install")), .cancel], icon: icon == nil ? .none : .site, picture: icon, input: name, placeholder: L10n.tr("Name"), requiresInput: true,
              messageSpacing: 8, inputSpacing: 18, buttonSpacing: 24)
    }

    /// SidebarMenus.confirmShare: a link others can open is about to be copied.
    public static func shareLink(kind: String) -> DesktopDialog {
        .init(title: L10n.tr("Send this \(kind) to anyone, on any browser."),
              message: L10n.tr("Anyone with this link can view your \(kind). Viewers won’t receive future updates and this permalink cannot be deleted."),
              actions: [DialogAction(L10n.tr("Copy Link to \(L10n.inline(kind))")), .cancel], icon: .envelope, top: 44, messageSpacing: 8, buttonSpacing: 32,
              width: 560, buttonOutset: 21, suppression: L10n.tr("Never show me this again."), inset: 48.5)
    }

    /// LittleWindowController.changeProfile.
    public static func littleProfile(_ name: String) -> DesktopDialog {
        .init(title: L10n.tr("Open this page in \(name)?"), message: L10n.tr("Each Profile has different browser data, so this webpage might look a little different."),
              actions: [DialogAction(L10n.tr("Change Profile")), .cancel], suppression: L10n.tr("Don’t ask again"))
    }

    /// ProfileMoveDialog: tabs are about to go to a space on another profile.
    public static func profileMove(_ move: ProfileMove) -> DesktopDialog {
        .init(title: move.title, message: move.message, actions: [DialogAction(move.confirm), .cancel], suppression: L10n.tr("Don’t ask again"), strong: move.space)
    }

    /// MainWindowController.showEditPinnedURLDialog.
    public static func pinnedURL(_ url: String) -> DesktopDialog {
        .init(title: L10n.tr("Edit Pinned URL"), message: L10n.tr("This is what opens first when you click this tab or its favicon."),
              actions: [DialogAction(L10n.tr("Save")), .cancel], icon: .none, input: url, placeholder: L10n.tr("Enter a URL…"),
              top: 55, inputSpacing: 15.5, buttonSpacing: 21, width: 393)
    }

    /// RiseHomeView.siteSheet: Add Website…, and a card's Edit….
    public static var addWebsite: DesktopDialog { website(L10n.tr("Add a Website"), L10n.tr("It shows in the row of sites under the search."), button: L10n.tr("Add"), name: "", url: "") }
    public static func editWebsite(name: String, url: String) -> DesktopDialog {
        website(L10n.tr("Edit “\(name)”"), L10n.tr("The card opens this address."), button: L10n.tr("Save"), name: name, url: url)
    }
    private static func website(_ title: String, _ message: String, button: String, name: String, url: String) -> DesktopDialog {
        var dialog = DesktopDialog(title: title, message: message, actions: [DialogAction(button), .cancel], icon: .none, input: name, buttonSpacing: 30)
        dialog.address = Address(value: url)
        return dialog
    }

    /// SearchEnginePicker.askForKagiLink; its third button is there once a link is.
    public static func kagiLink(_ token: String?) -> DesktopDialog {
        var dialog = DesktopDialog(title: L10n.tr("Kagi Private Session Link"),
                                   message: L10n.tr("Paste the private session link from Kagi's Account settings. Searches from this profile, its incognito spaces included, then use your Kagi account without signing in. Anyone with the link can search as you."),
                                   actions: [DialogAction(L10n.tr("Save")), .cancel] + (token == nil ? [] : [DialogAction(L10n.tr("Remove"), role: .secondary)]), icon: .none, input: "",
                                   placeholder: token.map { L10n.tr("Set (\(KagiSessionLink.masked($0)))") } ?? "https://kagi.com/search?token=…", requiresInput: true, buttonSpacing: 30)
        dialog.secret = true
        return dialog
    }
    public static var notKagiLink: DesktopDialog {
        .init(title: L10n.tr("That isn't a Kagi session link"), message: L10n.tr("Copy the private session link from kagi.com ▸ Settings ▸ Account and paste it whole."))
    }

    /// ProfilesPane.rename.
    public static func renameProfile(_ name: String) -> DesktopDialog {
        .init(title: L10n.tr("Rename your Profile"), message: L10n.tr("This won’t affect the names of any of the Spaces associated with this Profile."),
              actions: [DialogAction(L10n.tr("Save")), .cancel], icon: .none, input: name, requiresInput: true, buttonSpacing: 30, width: 496, buttonOutset: 0)
    }

    /// ProfilesPane.delete.
    public static func deleteProfile(_ name: String) -> DesktopDialog {
        .init(title: L10n.tr("Delete “\(name)”?"), message: L10n.tr("Deleting this Profile will permanently remove any cookies, history, preferences, and logins that belong to it."),
              actions: [DialogAction(L10n.tr("Delete Profile"), role: .destructive), .cancel])
    }

    /// What quitting asks first (AppDelegate.confirmQuit, confirmQuitCancellingDownloads); nil when it asks nothing.
    public static func quit(_ prompt: QuitPrompt) -> DesktopDialog? {
        switch prompt {
        case .none: nil
        case .confirmQuit:
            .init(title: L10n.tr("Quit Cra?"), actions: [DialogAction(L10n.tr("Quit")), .cancel, DialogAction(L10n.tr("Quit, and don’t ask again"), role: .secondary)],
                  icon: .application, buttonSpacing: 45.5)
        case .downloadsInProgress:
            .init(title: L10n.tr("Downloads in progress"), message: L10n.tr("There are downloads in progress. Closing the application will cancel them."),
                  actions: [DialogAction(L10n.tr("Close Cra")), DialogAction(L10n.tr("Keep browsing"), role: .cancel)], icon: .application)
        }
    }

    /// Whether the button at `index` takes a press, `held` while the default one is off.
    public func takes(_ index: Int, input: String?, held: Bool) -> Bool {
        actions.buttons.indices.contains(index) && actions.isEnabled(at: index, input: input, requiresInput: requiresInput, held: held)
    }

    /// As the interface draws it.
    public struct Look: Encodable, Equatable, Sendable {
        public struct Button: Encodable, Equatable, Sendable {
            /// Its place in the dialog's actions, back with a press.
            public var n: Int
            public var title: String
            public var key: String
            public var style: String
            /// At the card's left edge.
            public var leading: Bool
        }
        public struct Line: Encodable, Equatable, Sendable { public var line: String; public var details: [String] }
        public var title: String
        public var message: String
        public var heading: String?
        public var lines: [Line]
        public var icon: Icon
        public var picture: String?
        public var input: String?
        public var placeholder: String?
        public var requiresInput: Bool
        public var secret: Bool?
        public var address: Address?
        public var held: Bool
        public var spacing: [Double]
        public var width: Double
        public var outset: Double
        public var inset: Double
        public var suppression: String?
        public var strong: String?
        /// Left to right.
        public var buttons: [Button]
    }

    public func look(held: Bool) -> Look {
        let leading = actions.leadingOrder
        return Look(title: title, message: message, heading: heading, lines: lines.map { .init(line: $0.line, details: $0.details) }, icon: icon, picture: picture,
                    input: input, placeholder: placeholder, requiresInput: requiresInput, secret: secret, address: address, held: held, spacing: [top, messageSpacing, inputSpacing, buttonSpacing], width: width, outset: buttonOutset, inset: inset, suppression: suppression, strong: strong,
                    buttons: (leading + actions.trailingOrder).map { n in
            let button = actions.buttons[n]
            let style = switch button.role {
            case .primary: "accent"
            case .destructive: "destructive"
            case .secondary, .cancel: "secondary"
            }
            return .init(n: n, title: button.title, key: actions.key(at: n), style: style, leading: leading.contains(n))
        })
    }

    /// DialogPalette's two sheets as CSS colours (desktop/ui/src/dialog.json).
    public static var json: String {
        func hex(_ c: RGB) -> String { "#" + [c.r, c.g, c.b].map { let v = Int(($0 * 255).rounded()); return (v < 16 ? "0" : "") + String(v, radix: 16) }.joined() }
        func pair(_ of: (DialogPalette) -> RGB?) -> String {
            let (light, dark) = (of(.light).map(hex) ?? "transparent", of(.dark).map(hex) ?? "transparent")
            return light == dark ? light : "light-dark(\(light), \(dark))"
        }
        let colours: [(String, (DialogPalette) -> RGB?)] = [
            ("card", { $0.card }), ("title", { $0.title }), ("body", { $0.body }), ("label", { $0.label }),
            ("secondaryFill", { $0.secondaryFill }), ("secondaryEdge", { $0.secondaryEdge }), ("secondaryLip", { $0.secondaryLip }),
            ("secondaryBadge", { $0.secondaryBadge }), ("secondaryKey", { $0.secondaryKey }), ("secondaryHover", { $0.secondaryHover }),
            ("accentFill", { $0.accentFill }), ("accentEdge", { $0.accentEdge }), ("accentBadge", { $0.accentBadge }), ("accentLip", { $0.accentLip }),
            ("destructiveFill", { $0.destructiveFill }), ("destructiveLip", { $0.destructiveLip }),
            ("fieldFill", { $0.fieldFill }), ("fieldEdge", { $0.fieldEdge }), ("fieldText", { $0.fieldText }), ("arrow", { $0.arrow }), ("listFill", { $0.listFill }),
            ("checkboxFill", { $0.checkboxFill }), ("checkboxLabel", { $0.checkboxLabel }),
        ]
        return "{\n" + colours.map { "  \"\($0.0)\": \"\(pair($0.1))\"" }.joined(separator: ",\n") + "\n}\n"
    }
}

/// Chromium's install prompt as the engine tells it (engine/chromium/cra_desktop/install_prompt.cc), read by the Mac's rules.
public struct DesktopInstallAsk: Codable, Equatable, Sendable {
    public struct Permission: Codable, Equatable, Sendable {
        public var line: String
        public var details: [String]?
    }
    public var type: String
    public var name: String
    public var permissions: [Permission]
    public var extras: [String]
    public var icon: String?

    /// The sheet that asks it; nil when the prompt stays Chromium's.
    public var dialog: DesktopDialog? {
        let ask = ExtensionInstallAsk(bridge: [
            ExtensionInstallAsk.Key.type: type, ExtensionInstallAsk.Key.name: name, ExtensionInstallAsk.Key.extras: extras,
            ExtensionInstallAsk.Key.permissions: permissions.map { [ExtensionInstallAsk.Key.line: $0.line, ExtensionInstallAsk.Key.details: $0.details ?? []] as [String: Any] },
        ])
        return ask.flatMap { ExtensionInstallDialogText.takes($0) ? .install($0, picture: icon) : nil }
    }
}
