import CraCore
import Foundation

/// A group's icon on Open folders on cards [GroupIcon] (SpaceListView.groupIcon, TabIconPicker).
extension Shell {
    func logo(of group: SidebarItem) -> ShellState.Row.Logo? {
        func picture(_ key: String?) -> (String?, Bool?) {
            guard let key, let picture = Self.picture(TabIcons.picture(key)) else { return (nil, nil) }
            return (picture, TabCustomIcon.followsTheme(key: key) ? true : nil)
        }
        switch GroupIcon.shown(group, item: store.item, cards: store.settings.folderCards, siteIcons: store.settings.siteIconsOnFolders) {
        // An extension that groups its tabs isn’t heard of here yet, so no group has one that made it.
        case .folder, .maker: return nil
        case .empty: return .init(empty: true)
        case .picked(let key):
            let (icon, inked) = picture(key)
            return .init(icon: icon, inked: inked)
        case .tab(let id, _), .easel(let id):
            let tab = store.item(id)?.tab, (icon, inked) = picture(tab?.customIconKey)
            return .init(id: id, url: tab?.url, icon: icon, inked: inked, profile: profileFolder(of: id))
        }
    }

    private func picksLikeATab(_ item: SidebarItem) -> Bool {
        GroupIcon.picksLikeATab(item, item: store.item, cards: store.settings.folderCards, siteIcons: store.settings.siteIconsOnFolders)
    }

    /// GroupLookPicker.look.
    func iconPicks(_ item: SidebarItem) -> String? {
        guard picksLikeATab(item) else { return nil }
        return item.groupShowsFolder == true ? "folder" : item.groupIconKey == nil ? "logo" : "picked"
    }

    /// What the picker chose for a group: a picture, or (`choice`) "logo" or "folder". Nil: Arc's folder symbols are picked for it.
    func pick(icon picture: Data?, kind: String?, choice: String?, for group: SidebarItem) -> Bool? {
        guard picksLikeATab(group) else { return nil }
        let to: GroupIcon.Choice
        if let picture {
            guard let key = TabIcons.keep(picture, prefix: TabIcons.prefix(kind)) else { return false }
            to = .picked(key)
        } else { to = choice == "folder" ? .folder : .logo }
        if let old = store.chooseGroupIcon(to, for: group.id) { TabIcons.remove(old) }
        return true
    }
}
