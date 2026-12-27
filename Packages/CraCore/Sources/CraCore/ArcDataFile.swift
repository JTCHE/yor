import Foundation

/// "Arc Data Export.md", which Arc's Settings ▸ Advanced ▸ Export Data made, read back into spaces: Arc shut down on
/// 22 December 2026, and for whoever took Arc away the file is all that is left. Its format is ArcDataExport's.
///
/// The file has no titles, no icons and no themes. The list under "## Favorites" holds the favorites, the loose pinned
/// tabs and the today tabs one after the other, with nothing to tell them apart. They all come as pinned tabs: as today
/// tabs they would go to the archive by themselves, and as favorites hundreds of them could fill the top of the sidebar.
public enum ArcDataFile {
    public struct Folder: Equatable, Sendable {
        public var title: String
        public var tabs: [String]
        public var folders: [Folder]

        public init(title: String, tabs: [String] = [], folders: [Folder] = []) {
            (self.title, self.tabs, self.folders) = (title, tabs, folders)
        }
    }

    public struct Space: Equatable, Sendable {
        public var title: String
        /// Favorites, pinned and today tabs in one: to be pinned.
        public var tabs: [String]
        public var folders: [Folder]
        /// Addresses that can't work outside Arc, and lines that aren't what Arc writes.
        public var skipped: [ImportSkip]

        public init(title: String, tabs: [String] = [], folders: [Folder] = [], skipped: [ImportSkip] = []) {
            (self.title, self.tabs, self.folders, self.skipped) = (title, tabs, folders, skipped)
        }
    }

    public enum Problem: LocalizedError, Equatable {
        case notArcs, empty

        public var errorDescription: String? {
            switch self {
            case .notArcs: L10n.tr("This isn't the file Arc exports. Please select Arc Data Export.md.")
            case .empty: L10n.tr("The file has no tabs in it. Please try another one.")
            }
        }
    }

    /// Arc's name for it ends in .md; an editor or a mail may have made it a .txt.
    public static func takes(fileName: String) -> Bool {
        ["md", "markdown", "txt"].contains { fileName.lowercased().hasSuffix("." + $0) }
    }

    public static func spaces(in text: String) throws(Problem) -> [Space] {
        var spaces: [Space] = []
        // The folders open at this point, each with its heading's level, the deepest last.
        var open: [(level: Int, folder: Folder)] = []
        /// Right under a space's name, where the next heading is Arc's list and no folder.
        var listNext = false
        /// Arc's own heading was seen, and lines Arc never writes.
        var signed = false, foreign = false

        func shut(downTo level: Int) {
            while let last = open.last, last.level >= level {
                open.removeLast()
                if open.isEmpty { spaces[spaces.count - 1].folders.append(last.folder) } else { open[open.count - 1].folder.folders.append(last.folder) }
            }
        }

        let whole = text.hasPrefix("\u{FEFF}") ? text.dropFirst() : text[...]
        for raw in whole.split(whereSeparator: { $0 == "\n" || $0 == "\r\n" || $0 == "\r" }) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if let heading = heading(line) {
                if heading.level == 1 {
                    shut(downTo: 1)
                    spaces.append(Space(title: heading.title.isEmpty ? L10n.tr("Space \(spaces.count + 1)") : heading.title))
                    listNext = true
                    continue
                }
                guard !spaces.isEmpty else { throw .notArcs }
                if listNext && heading.level == 2 && heading.title == "Favorites" { signed = true } else {
                    shut(downTo: heading.level)
                    open.append((heading.level, Folder(title: heading.title.isEmpty ? L10n.tr("Untitled") : heading.title)))
                }
                listNext = false
                continue
            }
            guard !spaces.isEmpty else { throw .notArcs }
            listNext = false
            let item = line == "-" ? "" : line.hasPrefix("- ") ? line.dropFirst(2).trimmingCharacters(in: .whitespaces) : nil
            if item == "" { continue }
            guard let address = item, isAddress(address) else {
                foreign = true
                spaces[spaces.count - 1].skipped.append(ImportSkip(title: "", url: item ?? line, reason: .unreadable))
                continue
            }
            if let skip = ImportSkip.leftOut(address, title: "") { spaces[spaces.count - 1].skipped.append(skip) }
            guard ImportedAddress.keeps(address) else { continue }
            if open.isEmpty { spaces[spaces.count - 1].tabs.append(address) } else { open[open.count - 1].folder.tabs.append(address) }
        }
        guard !spaces.isEmpty, signed || !foreign else { throw .notArcs }
        shut(downTo: 1)
        func hasTabs(_ folder: Folder) -> Bool { !folder.tabs.isEmpty || folder.folders.contains(where: hasTabs) }
        guard spaces.contains(where: { !$0.tabs.isEmpty || $0.folders.contains(where: hasTabs) }) else { throw signed ? .empty : .notArcs }
        return spaces
    }

    /// "## Name", or the marks alone.
    private static func heading(_ line: String) -> (level: Int, title: String)? {
        let level = line.prefix { $0 == "#" }.count, rest = line.dropFirst(level)
        guard level > 0, rest.isEmpty || rest.first == " " else { return nil }
        return (level, rest.trimmingCharacters(in: .whitespaces))
    }

    /// A bare address, as the file has them: "https://…", "file:///…", "javascript:…", which alone may have spaces.
    private static func isAddress(_ text: String) -> Bool {
        guard let colon = text.firstIndex(of: ":"), let first = text.first, first.isASCII, first.isLetter else { return false }
        let scheme = text[..<colon]
        guard scheme.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "+-.".contains($0)) }), colon != text.index(before: text.endIndex) else { return false }
        return scheme.lowercased() == "javascript" || !text.contains(where: \.isWhitespace)
    }
}
