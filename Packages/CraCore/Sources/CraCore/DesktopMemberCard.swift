import Foundation

/// The member card (MemberCard) of Settings' first tab on Windows and Linux, as the interface draws it.
public struct DesktopMemberCard: Encodable, Equatable, Sendable {
    /// A round stamp: a word over its number, or under it.
    public struct Stamp: Encodable, Equatable, Sendable {
        public var over: String?
        public var number: String
        public var under: String?
    }
    public var name: String
    public var nickname: String
    public var since: String
    public var theme: Int
    public var stamps: [Stamp]
    /// The name picked for the card, and the account's, in its place while there is none.
    public var chosen: String
    public var account: String

    public init(_ card: MemberCard, chosen: String?, account: String, locale: Locale = .current) {
        (name, nickname, theme) = (card.name, card.nickname, card.theme)
        (self.chosen, self.account) = (chosen ?? "", account)
        let day = DateFormatter()
        (day.locale, day.calendar) = (locale, Calendar(identifier: .gregorian))
        day.setLocalizedDateFormatFromTemplate("dMMMy")
        since = day.string(from: card.since)
        stamps = card.stamps.map { stamp in
            switch stamp {
            case .early(let year): .init(over: L10n.tr("EARLY"), number: "’\(year % 100)")
            case .months(let n): .init(number: "\(n)", under: L10n.plural("MONTHS", n))
            case .anniversary(let n): .init(number: "\(n)", under: L10n.plural("YEARS", n))
            }
        }
    }

    /// The account's full name. Linux keeps an office and telephones after it, with commas between (passwd's GECOS field).
    public static func accountName(_ full: String) -> String {
        (full.split(separator: ",", omittingEmptySubsequences: false).first.map(String.init) ?? "").trimmingCharacters(in: .whitespaces)
    }

    /// The name typed for the card; nil: the account's.
    public static func chosenName(_ typed: String) -> String? {
        let name = typed.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return name.isEmpty ? nil : name
    }

    /// The day Cra's folder was made. Where the disk keeps no such day, its oldest file's, kept from then on (`kept`): the nickname
    /// and the colours come from it.
    public static func joined(kept: Date?, made: Date?, files: [Date], now: Date) -> Date { kept ?? made ?? files.min() ?? now }
}
