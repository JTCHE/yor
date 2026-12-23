import CraCore
import Foundation

/// Change Space Icon… (MainWindowController+SpaceMenu.swift), and a split's and a folder's Change Icon… (SpaceListView).
extension Shell {
    /// A stored picture for the interface: what another computer's sync wrote is shown only when it is what Cra stores.
    static func picture(_ data: Data?) -> String? { data.flatMap { DesktopIcon.isStoredPicture($0) ? $0.base64EncodedString() : nil } }

    func run(icon command: ShellCommand) -> Bool {
        guard let id = command.id else { return false }
        if command.do == .tintIcon {
            // More folder icons: its icon alone in the folder's place, or on its front (FolderIconPlacePicker).
            if store.settings.moreFolderIcons, let folder = store.item(id), folder.isFolder, !folder.isLiveFolder, !folder.isTabGroup {
                store.setFolderIconReplaces(command.on == true, for: id)
                return true
            }
            guard var space = store.space(id), space.iconImage?.isEmpty == false else { return false }
            space.iconImageTinted = command.on == true ? true : nil
            store.updateSpace(space)
            return true
        }
        let picture = command.path.flatMap { Data(base64Encoded: $0) }
        if command.path != nil, !(picture.map(DesktopIcon.isStoredPicture) ?? false) { return false }
        if store.item(id)?.isTab == true { return run(tabIcon: picture, kind: command.title, id) }
        let icon = SpaceIcon(emoji: command.emoji ?? "", symbol: command.title, image: picture)
        if var space = store.space(id) {
            space.icon = icon
            if picture != nil { space.iconImageTinted = command.on == true ? true : nil }
            store.updateSpace(space)
            return true
        }
        if let group = store.item(id), group.isFolder {
            if let done = pick(icon: picture, kind: command.title, choice: command.path == nil ? command.title : nil, for: group) { return done }
            guard command.path == nil, command.emoji == nil else { return false }
            store.setFolderIconPick(command.title.flatMap(FolderIconPick.init(pickerID:)), for: id)
            return true
        }
        guard store.item(id)?.isSplit == true, picture == nil else { return false }
        store.setSplitIcon(id, icon)
        return true
    }

    /// TabIconPicker.apply: what is picked is kept as a picture, drawn by the interface, and the one before thrown away.
    private func run(tabIcon picture: Data?, kind: String?, _ id: UUID) -> Bool {
        let old = store.item(id)?.tab?.customIconKey
        if let picture {
            guard let key = TabIcons.keep(picture, prefix: TabIcons.prefix(kind)) else { return false }
            store.setCustomIcon(key, for: id)
        } else {
            guard old != nil else { return false }
            store.setCustomIcon(nil, for: id)
        }
        if let old { TabIcons.remove(old) }
        return true
    }
}

/// FaviconCache's custom icons, in the same files. A page's own icon is Chrome's to keep here.
@MainActor
enum TabIcons {
    private static var read: [String: Data] = [:]
    private static func file(_ key: String) -> URL { AppPaths.favicons.appendingPathComponent(FaviconCache.fileName(key)) }

    /// None for a key of another computer's, whose picture stayed there: the site's icon shows.
    static func picture(_ key: String) -> Data? {
        if let data = read[key] { return data.isEmpty ? nil : data }
        let data = (try? Data(contentsOf: file(key))) ?? Data()
        read[key] = data
        return data.isEmpty ? nil : data
    }

    /// By what it was drawn from: "emoji", "symbol", or a picture.
    static func prefix(_ kind: String?) -> String { kind == "emoji" ? TabCustomIcon.emojiPrefix : kind == "symbol" ? TabCustomIcon.symbolPrefix : TabCustomIcon.imagePrefix }

    static func keep(_ picture: Data, prefix: String) -> String? {
        let key = prefix + UUID().uuidString.lowercased()
        do {
            try FileManager.default.createDirectory(at: AppPaths.favicons, withIntermediateDirectories: true)
            try picture.write(to: file(key), options: .atomic)
        } catch { return nil }
        read[key] = picture
        return key
    }

    static func remove(_ key: String) {
        guard key.hasPrefix(TabCustomIcon.imagePrefix) else { return }
        read[key] = nil
        try? FileManager.default.removeItem(at: file(key))
    }
}
