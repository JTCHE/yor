import CraCore
import Foundation
import Testing

struct DesktopHistoryDeletionTests {
    private let now = Date(timeIntervalSince1970: 1_790_000_000)
    private func answer(_ value: String) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: ["result": ["type": "string", "value": value]]), as: UTF8.self)
    }

    @Test func onlyChromiumsOwnPagesAreHeard() {
        #expect(DesktopHistoryDeletion.page("chrome://settings/clearBrowserData") == .settings && DesktopHistoryDeletion.page("chrome://settings") == .settings)
        #expect(DesktopHistoryDeletion.page("chrome://history/?q=a") == .history && DesktopHistoryDeletion.page("chrome://history/grouped") == .history)
        for other in ["https://settings/", "chrome://settings.example/", "chrome://extensions", "https://example.com/chrome://history", "yor", ""] { #expect(DesktopHistoryDeletion.page(other) == nil, "\(other)") }
    }

    @Test func theQuestionWaitsForItsAnswer() throws {
        for page in [DesktopHistoryDeletion.Page.settings, .history] {
            let asked = try #require(JSONSerialization.jsonObject(with: Data(DesktopHistoryDeletion.parameters(page).utf8)) as? [String: Any])
            #expect(asked["awaitPromise"] as? Bool == true && asked["returnByValue"] as? Bool == true && (asked["expression"] as? String)?.isEmpty == false)
        }
    }

    @Test func deleteBrowsingDataSaysHowFarBack() throws {
        let history = BrowsingDataClear.historyDataType
        #expect(try DesktopHistoryDeletion.heard(answer(#"[["\#(history)","browser.clear_data.cache"],4]"#), on: .settings, now: now) == .cleared(.allTime))
        #expect(try DesktopHistoryDeletion.heard(answer(#"[["\#(history)"],0]"#), on: .settings, now: now) == .cleared(.since(now.addingTimeInterval(-3600))))
        #expect(try DesktopHistoryDeletion.heard(answer(#"[["browser.clear_data.cookies"],4]"#), on: .settings, now: now) == .nothing, "history stays when only cookies go")
    }

    @Test func historySaysWhichPages() throws {
        #expect(try DesktopHistoryDeletion.heard(answer(#"["https://a.example/","https://b.example/x"]"#), on: .history, now: now) == .deleted(["https://a.example/", "https://b.example/x"]))
        #expect(try DesktopHistoryDeletion.heard(answer("[]"), on: .history, now: now) == .nothing)
        for broken in [nil, "", "{}", #"{"result":{"type":"object","subtype":"null","value":null}}"#] {
            #expect(DesktopHistoryDeletion.heard(broken, on: .history, now: now) == .nothing && !DesktopHistoryDeletion.waitsAgain(broken, at: "chrome://history", for: .history))
        }
    }

    /// Cookies alone went: the next Delete data is still heard. Not once the tab shows something else.
    @Test func itIsAskedAgainWhileThePageIsThere() throws {
        let cookies = try answer(#"[["browser.clear_data.cookies"],4]"#)
        #expect(DesktopHistoryDeletion.waitsAgain(cookies, at: "chrome://settings/privacy", for: .settings))
        #expect(!DesktopHistoryDeletion.waitsAgain(cookies, at: "https://example.com/", for: .settings) && !DesktopHistoryDeletion.waitsAgain(cookies, at: "chrome://history", for: .settings))
    }
}
