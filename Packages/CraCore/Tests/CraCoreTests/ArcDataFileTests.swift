import CraCore
import Testing

/// The file Arc's Settings ▸ Advanced ▸ Export Data left people with, read back (its format: ArcDataExport).
struct ArcDataFileTests {
    typealias Space = ArcDataFile.Space
    typealias Folder = ArcDataFile.Folder

    static let text = """
        # Home

        ## Favorites
        - https://mail.example.com/
        - https://example.com/today?q=1#there

        ## Reading
        - https://example.com/one

        ### Later
        - https://example.com/two

        #### Much later
        - https://example.com/three

        ### Sooner

        ## Empty

        # Work

        ## Favorites
        - https://work.example.com/

        """

    static let spaces = [
        Space(title: "Home", tabs: ["https://mail.example.com/", "https://example.com/today?q=1#there"], folders: [
            Folder(title: "Reading", tabs: ["https://example.com/one"], folders: [
                Folder(title: "Later", tabs: ["https://example.com/two"], folders: [Folder(title: "Much later", tabs: ["https://example.com/three"])]),
                Folder(title: "Sooner"),
            ]),
            Folder(title: "Empty"),
        ]),
        Space(title: "Work", tabs: ["https://work.example.com/"]),
    ]

    @Test func everySpaceWithItsFoldersInFolders() throws {
        #expect(try ArcDataFile.spaces(in: Self.text) == Self.spaces)
    }

    @Test(arguments: ["\r\n", "\r"]) func anotherSystemsLineEnds(_ end: String) throws {
        #expect(try ArcDataFile.spaces(in: Self.text.split(separator: "\n", omittingEmptySubsequences: false).joined(separator: end)) == Self.spaces)
    }

    @Test func aByteOrderMarkAndSpacesAtTheLinesEnds() throws {
        #expect(try ArcDataFile.spaces(in: "\u{FEFF}" + Self.text.split(separator: "\n", omittingEmptySubsequences: false).joined(separator: "  \n")) == Self.spaces)
    }

    /// What Cra writes in that format, as Arc did byte for byte (ArcDataExportTests), comes back as it was.
    @Test func whatIsExportedIsReadBack() throws {
        let read = try ArcDataFile.spaces(in: ArcDataExport.markdown(ArcDataExportTests().sidebar()))
        #expect(read.map(\.title) == ["Work", "Home"])
        #expect(read[0].tabs == ["https://mail.example.com/", "https://cal.example.com/", "https://docs.example.com/", "https://docs.example.com/after-folders", "https://news.example.com/story"])
        #expect(read[0].folders == [
            Folder(title: "Projects", tabs: ["https://example.com/board", "https://example.com/left", "https://example.com/right"], folders: [
                Folder(title: "Specs", tabs: ["https://example.com/spec"], folders: [Folder(title: "Drafts", tabs: ["https://example.com/draft"])]),
            ]),
            Folder(title: "Empty"),
        ])
        #expect(read[1] == Space(title: "Home", tabs: ["https://shop.example.com/"]))
    }

    /// Only the list right under a space's name is Arc's own; a folder may be called the same.
    @Test func aFolderNamedFavorites() throws {
        let read = try ArcDataFile.spaces(in: "# A\n\n## Favorites\n- https://example.com/1\n\n## Favorites\n- https://example.com/2\n")
        #expect(read == [Space(title: "A", tabs: ["https://example.com/1"], folders: [Folder(title: "Favorites", tabs: ["https://example.com/2"])])])
    }

    @Test func namesThatLookLikeMarkdownOrAreMissing() throws {
        let read = try ArcDataFile.spaces(in: "# # 1 *best*\n\n## Favorites\n- https://example.com/1\n\n## - list\n\n#\n\n## Favorites\n- https://example.com/2\n\n##\n- https://example.com/3\n")
        #expect(read == [
            Space(title: "# 1 *best*", tabs: ["https://example.com/1"], folders: [Folder(title: "- list")]),
            Space(title: "Space 2", tabs: ["https://example.com/2"], folders: [Folder(title: "Untitled", tabs: ["https://example.com/3"])]),
        ])
    }

    /// A level missing in between: the folder goes in the nearest one above it.
    @Test func aLevelMissing() throws {
        let read = try ArcDataFile.spaces(in: "# A\n\n## Favorites\n\n#### Deep\n- https://example.com/1\n\n### Less\n- https://example.com/2\n")
        #expect(read == [Space(title: "A", folders: [Folder(title: "Deep", tabs: ["https://example.com/1"]), Folder(title: "Less", tabs: ["https://example.com/2"])])])
    }

    /// Any address comes as from Arc itself; what can't work elsewhere is listed, and a damaged line too, never lost in silence.
    @Test func whatStaysBehindIsListed() throws {
        let read = try ArcDataFile.spaces(in: """
            # A

            ## Favorites
            - https://example.com/1
            - javascript:alert("a b")
            - file:///home/ada/a%20b.html
            - blob:https://example.com/5
            - about:blank
            - not an address
            -
            half a li

            ## Folder
            - cra://import
            - https://example.com/2
            """)
        #expect(read.count == 1)
        #expect(read[0].tabs == ["https://example.com/1", "javascript:alert(\"a b\")", "file:///home/ada/a%20b.html"])
        #expect(read[0].folders == [Folder(title: "Folder", tabs: ["https://example.com/2"])])
        #expect(read[0].skipped == [
            ImportSkip(title: "", url: "blob:https://example.com/5", reason: .onlyInItsBrowser),
            ImportSkip(title: "", url: "not an address", reason: .unreadable),
            ImportSkip(title: "", url: "half a li", reason: .unreadable),
            ImportSkip(title: "", url: "cra://import", reason: .craAddress),
        ])
    }

    @Test(arguments: [
        "", "\n\n", "Just words", "- https://example.com/\n",
        "# Read me\n\nA browser.\n\n## Install\n- https://example.com/download\n- Open it\n",
        "# Links\n\n- [Example](https://example.com/)\n", "# Chores\n\n## Today\n- milk\n",
        "<!DOCTYPE NETSCAPE-Bookmark-file-1><DL><p><DT><A HREF=\"https://example.com/\">Kept</A></DL>",
    ]) func anotherFileIsRefused(_ text: String) {
        #expect(throws: ArcDataFile.Problem.notArcs) { try ArcDataFile.spaces(in: text) }
    }

    @Test func arcsWithNoTabInIt() {
        #expect(throws: ArcDataFile.Problem.empty) { try ArcDataFile.spaces(in: "# A\n\n## Favorites\n\n## Folder\n") }
    }

    @Test func theFilesName() {
        #expect(ArcDataFile.takes(fileName: "Arc Data Export.md") && ArcDataFile.takes(fileName: "a.MD") && ArcDataFile.takes(fileName: "a.markdown") && ArcDataFile.takes(fileName: "a.txt"))
        #expect(!ArcDataFile.takes(fileName: "bookmarks.html") && !ArcDataFile.takes(fileName: "md"))
    }

    @Test func theProblemsSayWhatToDo() {
        #expect(ArcDataFile.Problem.notArcs.errorDescription == "This isn't the file Arc exports. Please select Arc Data Export.md.")
        #expect(ArcDataFile.Problem.empty.errorDescription == "The file has no tabs in it. Please try another one.")
    }
}
