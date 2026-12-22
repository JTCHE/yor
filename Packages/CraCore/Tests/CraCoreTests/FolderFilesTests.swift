#if !canImport(Darwin)
@testable import CraCore
import Foundation
import Testing

@Suite struct FolderFilesTests {
    @Test func aCloudsFileIsAwayAndNoLink() {
        #expect(FolderFiles.read(attributes: 0x20, tag: 0) == (.file, .here))
        // As OneDrive keeps one it hasn't brought down: OFFLINE, RECALL_ON_DATA_ACCESS and a reparse point of its own.
        #expect(FolderFiles.read(attributes: 0x40_1620, tag: 0x9000_601A) == (.file, .away))
        #expect(FolderFiles.read(attributes: 0x4_0010, tag: 0) == (.folder, .away))
        #expect(FolderFiles.read(attributes: 0x1000, tag: 0) == (.file, .away))
        // The same one brought down.
        #expect(FolderFiles.read(attributes: 0x420, tag: 0x9000_601A) == (.file, .here))
        #expect(FolderFiles.read(attributes: 0x410, tag: 0xA000_0003) == (.link, .here))
        #expect(FolderFiles.read(attributes: 0x420, tag: 0xA000_000C) == (.link, .here))
        // A tag means nothing without its attribute.
        #expect(FolderFiles.read(attributes: 0x20, tag: 0xA000_000C) == (.file, .here))
    }

    @Test func anyDateReads() {
        #expect(FolderFiles.date(filetime: 116_444_736_000_000_000) == Date(timeIntervalSince1970: 0))
        #expect(FolderFiles.date(filetime: 0) < Date(timeIntervalSince1970: 0))
        #expect(FolderFiles.date(filetime: .max) > Date())
    }

    @Test func aFolderIsListedWithItsLinksAndWithoutWhatIsGone() throws {
        let files = FileManager.default, folder = files.temporaryDirectory.appendingPathComponent("cra-folder-\(UUID())", isDirectory: true)
        defer { try? files.removeItem(at: folder) }
        try files.createDirectory(at: folder.appendingPathComponent("inside"), withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("é 日.txt")
        try Data([1]).write(to: file)
        try files.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1000)], ofItemAtPath: file.path)
        var found: [String: FolderFiles.File] = [:]
        FolderFiles.each(in: folder.path) { found[$0.name] = $0 }
        #expect(found.keys.sorted() == ["inside", "é 日.txt"])
        #expect(found["inside"]?.kind == .folder)
        #expect(found["é 日.txt"].map { [$0.date.timeIntervalSince1970, $0.kind == .file ? 1 : 0, $0.onDisk == .here ? 1 : 0] } == [1000, 1, 1])
        #expect(FolderFiles.onDisk(file.path) == .here && FolderFiles.onDisk(folder.path) == .here)
        #expect(FolderFiles.onDisk(folder.path + "/gone") == .gone)
        FolderFiles.each(in: folder.path + "/gone") { _ in Issue.record("no such folder") }
    }
}
#endif
