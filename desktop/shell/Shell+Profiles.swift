import CraCore
import Foundation

/// One Chromium profile per Cra profile, as on the Mac: the shell names each page's folder, the engine loads it there.
extension Shell {
    /// The folder `tab`'s page loads in, its container's, its favorites list's or its space's; nil: Default's.
    func profileFolder(of tab: UUID) -> String? {
        store.profilePath(item: tab).map { URL(fileURLWithPath: $0).lastPathComponent }
    }

    /// The profiles a space can take, Default first.
    var profileRows: [ShellState.Profile] {
        [.init(id: nil, name: store.profileName(nil))] + store.profiles.map { .init(id: $0.id, name: $0.name) }
    }

    /// NewProfileDialog, or ChangeProfileDialog for a space; none once that space is gone.
    var profileDialogState: ProfileDialogState? {
        guard let asked = profileDialog, asked.space.map({ store.space($0) != nil }) ?? true else { return nil }
        let note = ProfileSyncNote.runs(syncOn: shared.sync.location != nil)
        return .init(change: asked.change, space: asked.space, note: [note.lead, note.bold, note.tail])
    }

    func run(profiles command: ShellCommand) -> Bool {
        guard !store.isStandalone(window: window) else { return false }
        switch command.do {
        case .profileDialog:
            if command.on == false { profileDialog = nil; return true }
            guard command.id.map({ store.space($0) != nil }) ?? true else { return false }
            profileDialog = .init(change: false, space: command.id)
        case .setProfile:
            // `title`: the profile's id; none: Default.
            let profile = command.title.flatMap(UUID.init(uuidString:))
            guard let id = command.id, store.space(id) != nil, !store.isIncognito(space: id),
                  command.title == nil || profile.map({ store.profile($0) != nil }) == true else { return false }
            profileDialog = nil
            store.setProfile(profile, forSpace: id)
        case .newProfile:
            guard let name = command.title?.trimmingCharacters(in: .whitespaces), !name.isEmpty else { return false }
            let made = store.createProfile(name: name), ticked = Set(command.ids ?? [])
            for space in store.orderedSpaces where ticked.contains(space.id) && !store.isIncognito(space: space.id) { store.setProfile(made.id, forSpace: space.id) }
            profileDialog = nil
        default: return false
        }
        return true
    }
}

struct ProfileDialogAsk { var change: Bool; var space: UUID? }

struct ProfileDialogState: Encodable {
    var change: Bool
    /// The one to change, or ticked for a new profile.
    var space: UUID?
    /// ProfileSyncNote's line, its middle bold.
    var note: [String]
}
