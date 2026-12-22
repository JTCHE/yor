import Testing
@testable import CraCore

@Suite struct DesktopEmptyPageTests {
    @Test func onlyAWebsiteIsWaitedFor() {
        #expect(DesktopEmptyPage.waits(url: "https://app.example/home") && DesktopEmptyPage.waits(url: "http://a.example"))
        #expect(["", "about:blank", "chrome://settings", "file:///a.html", "chrome-extension://abc/page.html"].allSatisfy { !DesktopEmptyPage.waits(url: $0) })
    }

    @Test func theBarStaysWhileThePageSaysItIsEmptyAndNotForEver() {
        #expect(DesktopEmptyPage.stillEmpty(answer: "false", waited: 1))
        #expect(!DesktopEmptyPage.stillEmpty(answer: "true", waited: 1))
        #expect(!DesktopEmptyPage.stillEmpty(answer: "", waited: 1) && !DesktopEmptyPage.stillEmpty(answer: nil, waited: 1))
        #expect(!DesktopEmptyPage.stillEmpty(answer: "false", waited: DesktopEmptyPage.patience))
    }
}
