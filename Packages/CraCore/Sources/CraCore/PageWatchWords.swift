import Foundation

/// Notify Me without a model, for the computers that have none (Windows, Linux): the same stages as on the Mac
/// (`PageWatchJudging`), each answered by plain rules in English and French instead of Apple Intelligence. Nothing leaves the
/// computer. A sentence about a price or another number is compared in code, as on the Mac; any other sentence matches when a
/// line that appeared has most of its words and isn't its contrary ("out of stock" for "in stock"); and any change counts but
/// one of a date, a clock or a counter. It understands less than a model, and the popover says what to write.
public enum PageWatchWords {
    public static var calls: PageWatchModelCalls {
        PageWatchModelCalls(
            condition: { .answer(condition($0.text)) },
            question: { .answer($0.text) },
            amounts: { .answer(amounts($0.text, diff: $0.diff)) },
            evidence: { .answer(evidence($0.text, in: Array($0.lines.prefix($0.fitted.addedShown)))) },
            line: { _ in .answer(.yes) },
            lines: { _ in .answer(.no) },
            anyChange: { .answer(anyChange($0.diff)) })
    }

    // MARK: A sentence

    private static let below: Set<String> = ["below", "under", "beneath", "less", "sous", "dessous", "moins", "inférieur", "inférieure"]
    private static let above: Set<String> = ["above", "over", "more", "exceeds", "exceed", "least", "plus", "dessus", "dépasse", "dépasser", "supérieur", "supérieure"]
    private static let falls: Set<String> = ["drop", "drops", "dropped", "fall", "falls", "down", "decrease", "decreases", "lower", "cheaper", "baisse", "baissent", "baisser", "diminue", "descend", "chute"]
    private static let rises: Set<String> = ["rise", "rises", "up", "increase", "increases", "higher", "augmente", "augmenter", "monte", "hausse"]
    private static let reductions: Set<String> = ["discount", "off", "rebate", "remise", "réduction", "rabais"]
    /// What a price goes by, first the word a price is looked for with.
    private static let prices: Set<String> = ["price", "prices", "cost", "costs", "fare", "prix", "tarif", "tarifs", "coût", "cheaper", "cher"]
    private static let numbers: Set<String> = ["number", "count", "rate", "temperature", "score", "nombre", "taux", "température"]

    private static func words(_ text: String) -> [String] { text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) }

    /// Whether `sentence` is about a number, and which way.
    static func condition(_ sentence: String) -> PageWatchConditionReply {
        let words = words(sentence), said = Set(words)
        let amount = written(in: sentence).first
        let reduction = !said.isDisjoint(with: reductions) && (amount == nil || amount!.kind != .money)
        let price = !said.isDisjoint(with: prices) || amount?.kind == .money
        guard let quantity = reduction ? "%" : price ? "price" : words.first(where: numbers.contains) ?? (amount?.kind == .percent ? "%" : nil) else {
            return .init(number: "", direction: .none, amount: "")
        }
        let direction: PageWatchConditionReply.Direction
        // "At least 30 % off" before "less": the amount's own word is nearer than the number's way.
        if amount != nil, !said.isDisjoint(with: below) || sentence.contains("<") { direction = .fallsBelow }
        else if amount != nil, !said.isDisjoint(with: above) || sentence.contains(">") { direction = .risesAbove }
        else if !said.isDisjoint(with: falls) { direction = .goesDown }
        else if !said.isDisjoint(with: rises) || reduction { direction = .goesUp }
        else { return .init(number: "", direction: .none, amount: "") }
        return .init(number: quantity, direction: direction, amount: amount?.text ?? "", isReduction: reduction)
    }

    // MARK: A number

    enum Kind { case money, percent, plain }

    /// The amounts `text` writes, with their sign: "$1,299.00", "300 €", "-40 %".
    static func written(in text: String) -> [(text: String, kind: Kind)] {
        let number = #"[0-9](?:[0-9]|[.,'’\x{00A0}\x{202F} ](?=[0-9]))*"#
        let pattern = "[-\u{2212}]?(?:([$€£¥])\\s?\(number)|\(number)\\s?(?:([$€£¥]|(?:EUR|USD|GBP|CHF|CAD)\\b)|(%))|\(number))"
        guard let search = try? NSRegularExpression(pattern: pattern) else { return [] }
        return search.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
            guard let range = Range(match.range, in: text) else { return nil }
            let has = { (n: Int) in match.range(at: n).location != NSNotFound }
            let found = String(text[range])
            return PageWatchAmount.value(found) == nil ? nil : (found, has(1) || has(2) ? .money : has(3) ? .percent : .plain)
        }
    }

    /// The number named `quantity` before and after: of the lines that appeared, the first with its word, else the first with an
    /// amount of its kind; and of those that went, the one most like it.
    static func amounts(_ quantity: String, diff: PageWatchDiff) -> PageWatchAmountsReply {
        let kind: Kind = quantity == "%" ? .percent : quantity == "price" ? .money : .plain
        func amount(_ line: String) -> String? {
            let all = written(in: line)
            return (all.first { $0.kind == kind } ?? (kind == .money && names(line, quantity) || kind == .plain ? all.first : nil))?.text
        }
        let added = diff.added.filter { amount($0) != nil }
        guard let after = added.first(where: { names($0, quantity) }) ?? (kind == .plain ? nil : added.first) else { return .init(before: "", after: "") }
        let like = shape(after)
        let removed = diff.removed.filter { amount($0) != nil }
        let before = removed.first { shape($0) == like } ?? removed.first { names($0, quantity) } ?? (kind == .plain ? nil : removed.first)
        return .init(before: before.flatMap(amount) ?? "", after: amount(after) ?? "")
    }

    private static func names(_ line: String, _ quantity: String) -> Bool {
        let said = Set(words(line))
        return quantity == "price" ? !said.isDisjoint(with: prices) : said.contains(quantity)
    }

    // MARK: Words

    /// Words of a sentence that say nothing of what is on the page.
    private static let idle: Set<String> = [
        "the", "and", "for", "when", "tell", "notify", "let", "know", "there", "this", "that", "are", "was", "has", "have", "with", "back", "again", "once", "becomes", "become",
        "any", "new", "page", "site", "appears", "appear", "comes", "come", "out", "will", "his", "her", "its",
        "les", "des", "une", "est", "sont", "quand", "lorsque", "dès", "que", "qui", "pour", "avec", "dans", "sur", "nouveau", "nouvelle", "nouveaux", "nouvelles", "nouvel", "dit", "moi", "préviens", "prévenir",
        "cette", "ces", "son", "ses", "aux", "retour", "redevient", "devient", "apparaît", "sort", "revient", "soit",
    ]
    /// What makes a line the contrary of what was asked for.
    private static let contrary: Set<String> = ["not", "no", "out", "sold", "unavailable", "without", "rupture", "épuisé", "épuisée", "épuisés", "indisponible", "indisponibles", "pas", "non", "aucun", "aucune"]

    /// The number of the line that has at least two thirds of the sentence's words, the most first; 0 for none.
    static func evidence(_ sentence: String, in lines: [String]) -> Int {
        let asked = Set(PageWatchDiff.words(sentence)).subtracting(idle)
        guard !asked.isEmpty else { return 0 }
        let denied = Set(words(sentence)).intersection(contrary)
        var best = (line: 0, score: (asked.count * 2 + 2) / 3 - 1)
        for (n, line) in lines.enumerated() {
            guard Set(words(line)).intersection(contrary).subtracting(denied).isEmpty else { continue }
            let has = Set(PageWatchDiff.words(line)), score = asked.filter { PageWatchDiff.has(has, $0) }.count
            if score > best.score { best = (n + 1, score) }
        }
        return best.line
    }

    // MARK: Any change

    private static let clock: Set<String> = [
        "ago", "second", "seconds", "minute", "minutes", "min", "hour", "hours", "day", "days", "week", "weeks", "month", "months", "year", "years", "today", "yesterday", "just", "now", "a", "an",
        "january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
        "jan", "feb", "mar", "apr", "jun", "jul", "aug", "sep", "sept", "oct", "nov", "dec", "mon", "tue", "wed", "thu", "fri", "sat", "sun", "am", "pm",
        "il", "y", "secondes", "heure", "heures", "jour", "jours", "semaine", "semaines", "mois", "ans", "hier", "aujourd", "hui", "une", "un",
        "janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche",
    ]

    /// A line without its dates, clocks and counts; its prices and percentages stay.
    static func shape(_ line: String) -> String {
        words(line).filter { word in !clock.contains(word) && !word.contains(where: \.isNumber) }.joined(separator: " ")
    }
    private static func worth(_ line: String) -> String {
        ([shape(line)] + written(in: line).filter { $0.kind != .plain }.map(\.text)).joined(separator: "|")
    }

    static func anyChange(_ diff: PageWatchDiff) -> PageWatchAnswer {
        let gone = Set(diff.removed.map(worth)), come = Set(diff.added.map(worth))
        func news(_ lines: [String], _ other: Set<String>) -> String? { lines.first { let w = worth($0); return w != "" && !other.contains(w) } }
        if let line = news(diff.added, gone) { return .init(matches: true, summary: line) }
        if let line = news(diff.removed, come) { return .init(matches: true, summary: L10n.tr("No longer there: \(line)")) }
        return PageWatchJudging.noMatch(diff)
    }
}
