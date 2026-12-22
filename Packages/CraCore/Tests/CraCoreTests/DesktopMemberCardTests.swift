import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopMemberCardTests {
    private let since = Date(timeIntervalSince1970: 1_796_000_000)

    @Test func saysWhatTheMacsDoes() {
        let card = MemberCard(fullName: "Ada  Lovelace", since: since, now: since.addingTimeInterval(100 * 86_400))
        let look = DesktopMemberCard(card, chosen: nil, account: "Ada Lovelace", locale: Locale(identifier: "en_GB"))
        #expect([look.name, look.nickname, look.chosen, look.account] == ["Ada Lovelace", card.nickname, "", "Ada Lovelace"])
        #expect(look.since.contains("2026") && look.theme == card.theme)
        #expect(look.stamps == [.init(over: "EARLY", number: "’26"), .init(number: "3", under: "MONTHS")])
        let later = MemberCard(fullName: "Ada", since: since, now: since.addingTimeInterval(800 * 86_400))
        #expect(DesktopMemberCard(later, chosen: "Ada", account: "").stamps.last == .init(number: "2", under: "YEARS"))
    }

    @Test func theAccountsNameIsWithoutItsOffice() {
        #expect(["Ada Lovelace,Room 1,555,", "Ada Lovelace", ",,,", ""].map(DesktopMemberCard.accountName) == ["Ada Lovelace", "Ada Lovelace", "", ""])
    }

    @Test func aBlankNameIsNone() {
        #expect(["  Ada   L ", "   ", ""].map(DesktopMemberCard.chosenName) == ["Ada L", nil, nil])
    }

    @Test func theDayStaysTheSame() {
        let old = since.addingTimeInterval(-500), now = since.addingTimeInterval(900)
        #expect(DesktopMemberCard.joined(kept: old, made: since, files: [], now: now) == old)
        #expect(DesktopMemberCard.joined(kept: nil, made: since, files: [old], now: now) == since)
        #expect(DesktopMemberCard.joined(kept: nil, made: nil, files: [since, old], now: now) == old)
        #expect(DesktopMemberCard.joined(kept: nil, made: nil, files: [], now: now) == now)
    }
}
