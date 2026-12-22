import Foundation

/// Counted text read from a `.stringsdict` by Cra itself, for the systems whose Foundation reads none (Linux and Windows:
/// swift-corelibs-foundation ends the process on such an entry). The forms and the rules are those macOS uses, Unicode's
/// plural rules for whole numbers. Tested against Foundation's own reading on macOS.
public struct L10nPluralForms: Sendable, Equatable {
    /// By key: what is around the count, and the forms of it.
    struct Entry: Sendable, Equatable {
        var before: String, after: String
        var forms: [String: String]
    }
    let entries: [String: Entry]

    /// The entries of `<folder>/Localizable.stringsdict` that are safe (`L10nPlurals.safe`).
    public init(folder: URL) {
        let data = try? Data(contentsOf: folder.appendingPathComponent("Localizable.stringsdict"))
        let plist = data.flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) } as? [String: Any]
        entries = (plist ?? [:]).compactMapValues { value in
            guard L10nPlurals.safe(value), let entry = value as? [String: Any], let format = entry["NSStringLocalizedFormatKey"] as? String,
                  let start = format.range(of: "%#@"), let end = format.range(of: "@", range: start.upperBound..<format.endIndex),
                  let variable = entry[String(format[start.upperBound..<end.lowerBound])] as? [String: Any]
            else { return nil }
            return Entry(before: String(format[..<start.lowerBound]), after: String(format[end.upperBound...]), forms: variable.compactMapValues { $0 as? String })
        }
    }

    /// The text for `count` of `key`, still with its `%lld`; nil without an entry. A form the language's file leaves out
    /// is its "other"; a "zero" one is used for none in any language, as macOS does.
    public func format(_ key: String, count: Int, language: String) -> String? {
        guard let entry = entries[key], let other = entry.forms["other"] else { return nil }
        let form = (count == 0 ? entry.forms["zero"] : nil) ?? entry.forms[Self.category(count, language: language)] ?? other
        return entry.before + form + entry.after
    }

    /// Every form by "key|form", for the interface, which counts too (desktop/ui/src/l10n.ts).
    public var flat: [String: String] {
        entries.reduce(into: [:]) { out, entry in
            for (form, text) in entry.value.forms where !form.hasPrefix("NS") { out["\(entry.key)|\(form)"] = entry.value.before + text + entry.value.after }
        }
    }

    /// Which form a whole number takes: Unicode CLDR's cardinal rules, for the languages with rules of their own among
    /// those browsers are translated to; the rest are English's.
    public static func category(_ count: Int, language: String) -> String {
        let n = count.magnitude, ten = n % 10, hundred = n % 100
        let teens = (11...14).contains(hundred)
        switch language.replacingOccurrences(of: "_", with: "-").split(separator: "-").first.map({ $0.lowercased() }) ?? "en" {
        case "ja", "ko", "zh", "vi", "th", "id", "ms", "lo", "my": return "other"
        case "fr": return n <= 1 ? "one" : n % 1_000_000 == 0 ? "many" : "other"
        case "pt": return (language.uppercased().hasSuffix("PT") && language.count > 2 ? n == 1 : n <= 1) ? "one" : n > 0 && n % 1_000_000 == 0 ? "many" : "other"
        case "es", "it", "ca": return n == 1 ? "one" : n > 0 && n % 1_000_000 == 0 ? "many" : "other"
        case "hi", "bn", "fa", "gu", "kn", "am", "zu", "hy": return n <= 1 ? "one" : "other"
        case "ru", "uk", "be": return ten == 1 && !teens ? "one" : (2...4).contains(ten) && !teens ? "few" : "many"
        case "sr", "hr", "bs": return ten == 1 && !teens ? "one" : (2...4).contains(ten) && !teens ? "few" : "other"
        case "pl": return n == 1 ? "one" : (2...4).contains(ten) && !teens ? "few" : "many"
        case "cs", "sk": return n == 1 ? "one" : (2...4).contains(n) ? "few" : "other"
        case "ro": return n == 1 ? "one" : n == 0 || (1...19).contains(hundred) ? "few" : "other"
        case "lt": return ten == 1 && !(11...19).contains(hundred) ? "one" : (2...9).contains(ten) && !(11...19).contains(hundred) ? "few" : "other"
        case "lv": return ten == 0 || (11...19).contains(hundred) ? "zero" : ten == 1 ? "one" : "other"
        case "sl": return hundred == 1 ? "one" : hundred == 2 ? "two" : (3...4).contains(hundred) ? "few" : "other"
        case "he": return n == 1 ? "one" : n == 2 ? "two" : "other"
        case "ar": return n == 0 ? "zero" : n == 1 ? "one" : n == 2 ? "two" : (3...10).contains(hundred) ? "few" : (11...99).contains(hundred) ? "many" : "other"
        case "is", "mk": return ten == 1 && hundred != 11 ? "one" : "other"
        default: return n == 1 ? "one" : "other"
        }
    }
}
