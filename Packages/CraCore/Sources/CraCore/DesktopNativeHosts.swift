import Foundation

/// The programs an extension talks to (1Password, KeePassXC…) on Linux (NativeMessagingHosts on the Mac): each installs its
/// manifest in the folders of the browsers it knows, never in this one's. The manifests are linked into the engine's own
/// NativeMessagingHosts folder at each start, and Chromium reads them there as its own: it lets in only the extensions
/// `allowed_origins` names. Links, not copies: a program that rewrites its manifest is followed.
///
/// Windows needs nothing: Chromium's own build there reads its registry key, then Chrome's (launch_context_win.cc).
public enum DesktopNativeHosts {
    /// Where the manifests are looked for, the first one that has a name winning: Chrome's, where every program installs,
    /// then Chromium's, then the folders for everyone on the computer.
    public static func folders(config: String) -> [String] {
        ["\(config)/google-chrome/NativeMessagingHosts", "\(config)/chromium/NativeMessagingHosts",
         "/etc/opt/chrome/native-messaging-hosts", "/etc/chromium/native-messaging-hosts"]
    }

    /// Not linked: a program that drives "Chrome" through its extension can't tell this browser from it (the Mac's list), and
    /// those that need local agents allowed (KnownNativeHosts.leftOut).
    public static func leftOut(localAgents: Bool) -> Set<String> {
        KnownNativeHosts.leftOut(localAgents: localAgents).union(["com.openai.codexextension.json"])
    }

    /// Makes the links in `destination` again. A plain file there is the person's own and stays, before any link of its name.
    /// The names linked.
    @discardableResult
    public static func link(into destination: URL, from folders: [String], leftOut: Set<String>, files: FileManager = .default) -> [String] {
        let there = (try? files.contentsOfDirectory(atPath: destination.path)) ?? []
        for name in there where (try? files.destinationOfSymbolicLink(atPath: destination.appendingPathComponent(name).path)) != nil {
            try? files.removeItem(at: destination.appendingPathComponent(name))
        }
        var linked: [String] = []
        for folder in folders {
            let from = URL(fileURLWithPath: folder, isDirectory: true)
            for name in ((try? files.contentsOfDirectory(atPath: folder)) ?? []).sorted() where name.hasSuffix(".json") && !leftOut.contains(name) {
                let manifest = from.appendingPathComponent(name), link = destination.appendingPathComponent(name)
                // A dangling link of a program that is gone is passed over, for one that is there further on.
                guard files.isReadableFile(atPath: manifest.path), !files.fileExists(atPath: link.path) else { continue }
                try? files.createDirectory(at: destination, withIntermediateDirectories: true)
                if (try? files.createSymbolicLink(at: link, withDestinationURL: manifest)) != nil { linked.append(name) }
            }
        }
        return linked
    }
}
