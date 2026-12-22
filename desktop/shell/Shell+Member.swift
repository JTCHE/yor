import CraCore
import Foundation

/// "Share Cra with a friend" (ShareCraSheet), over the window.
struct ShareCraState: Encodable {
    var message = L10n.named(ShareCra.message)
    var link = DesktopLinks.share
}

/// Settings' first tab: the member card, and Cra shared with a friend.
extension Shell {
    var accountName: String { DesktopMemberCard.accountName(NSFullUserName()) }
    var memberName: String { store.settings.memberFullName(macName: accountName) }

    var memberCard: DesktopMemberCard {
        .init(MemberCard(fullName: memberName.allSatisfy(\.isWhitespace) ? L10n.named("Cra Member") : memberName, since: Self.joined, now: Date()), chosen: store.settings.memberName, account: accountName, locale: Locale(identifier: L10n.language))
    }

    private static let joined: Date = {
        let key = "memberSince", kept = UserDefaults.standard.object(forKey: key) as? Date
        let folder = AppPaths.supportDir, files = FileManager.default
        let dates = kept != nil ? [] : ((try? files.contentsOfDirectory(atPath: folder.path)) ?? []).compactMap {
            (try? files.attributesOfItem(atPath: folder.appendingPathComponent($0).path))?[.modificationDate] as? Date
        }
        let day = DesktopMemberCard.joined(kept: kept, made: (try? files.attributesOfItem(atPath: folder.path))?[.creationDate] as? Date, files: dates, now: Date())
        if kept == nil { UserDefaults.standard.set(day, forKey: key) }
        return day
    }()

    /// `title`: "name", typed for the card in `text`; "save", its picture there in base64; "copied"; "default".
    func run(memberCard command: ShellCommand) -> Bool {
        switch command.title {
        case "name": store.settings.memberName = DesktopMemberCard.chosenName(command.text ?? "")
        case "save":
            guard let picture = command.text, let png = Data(base64Encoded: picture), png.starts(with: [0x89, 0x50, 0x4E, 0x47]) else { return false }
            // A test's, in place of the dialog.
            if ProcessInfo.processInfo.environment["CRA_TEST_EXPORT_DATA"] == "1" {
                try? png.write(to: AppPaths.file("card.png"))
            } else { shared.order("saveFile", text: picture, title: "My Yor Card.png", n: 2, in: window) }
        case "default": perform("setDefaultBrowser")
        default: return false
        }
        return true
    }

    /// `title` "open"; anything else closes it.
    func run(shareCra command: ShellCommand) -> Bool {
        sharesCra = command.title == "open"
        return true
    }
}
