#if os(Linux)
import CraCore
import Foundation
import Testing

/// DirectoryEntryTests' whole names, on Linux: Settings Sync's prune reads its folder by them.
@Test func aFoldersNamesComeBackWholeOnLinux() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cra-dirent-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let made: Set<String> = ["a", "sidebar.json", ".hidden.tmp", "Ærø æblegrød 🍎.png", String(repeating: "x", count: 255)]
    for name in made { try Data().write(to: folder.appendingPathComponent(name)) }
    let dir = try #require(opendir(folder.path))
    defer { closedir(dir) }
    var names: Set<String> = []
    while let entry = readdir(dir) { names.insert(DirectoryEntry.name(entry)) }
    #expect(names == made.union([".", ".."]))
}
#endif
