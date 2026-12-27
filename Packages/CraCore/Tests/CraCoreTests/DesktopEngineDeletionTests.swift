import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopEngineDeletionTests {
    private func told(_ title: String?, _ time: Double? = nil, _ text: String? = nil, folder: String? = "Default") -> DesktopEngineDeletion? {
        DesktopEngineDeletion(folder: folder, title: title, time: time, text: text)
    }

    @Test func aTimeOrPagesAreDeleted() {
        #expect(told("all") == .range(.allTime))
        #expect(told("since", 60) == .range(.since(Date(timeIntervalSince1970: 60))))
        #expect(told("before", 60, folder: "Profile 2") == .range(.before(Date(timeIntervalSince1970: 60))))
        #expect(told("pages", nil, "https://a.example/\nhttps://b.example/\n") == .pages(["https://a.example/", "https://b.example/"]))
    }

    @Test func whatSaysNothingDeletesNothing() {
        #expect(told("since") == nil)
        #expect(told("pages", nil, "") == nil)
        #expect(told("other", 60) == nil)
        #expect(told("all", folder: nil) == nil)
    }

    @Test func aContainersHistoryIsItsOwn() {
        let folder = "Container \(UUID().uuidString)"
        #expect(ChromiumProfileFolder.isContainer(folder))
        #expect(told("all", folder: folder) == nil)
    }
}
