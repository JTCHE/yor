@testable import CraCore
import Foundation
import Testing

struct PageWatchWordsTests {
    private func judged(_ lookFor: String, _ old: [String], _ new: [String]) async -> PageWatchAnswer? {
        let watch = PageWatch(url: "https://a.test/", title: "A", lookFor: lookFor, createdAt: .distantPast)
        let result = await PageWatchJudging.judge(watch, diff: PageWatchDiff(old: old, new: new), language: "English", calls: PageWatchWords.calls)
        guard case .answer(let answer) = result.judgement else { return nil }
        return answer
    }

    @Test("A price is compared, in English and in French", arguments: [
        ("the price drops below $300", "Price: $349.99", "Price: $279.99", true),
        ("the price drops below $300", "Price: $349.99", "Price: $319.99", false),
        ("the price drops below $300", "Price: $250.00", "Price: $279.99", false),
        ("le prix passe sous 300 €", "Prix 349,99 €", "Prix 279,99 €", true),
        ("moins de 1 200 €", "1 299,00 €", "1 199,00 €", true),
        ("le prix baisse", "Prix 349,99 €", "Prix 359,99 €", false),
        ("the price goes up", "$20", "$25", true),
        ("a discount of at least 30%", "Save 10%", "Save 40%", true),
        ("30 % de remise au moins", "-10 %", "-20 %", false),
    ])
    func prices(lookFor: String, old: String, new: String, matches: Bool) async {
        let answer = await judged(lookFor, ["Shoes", old], ["Shoes", new])
        #expect(answer?.matches == matches)
    }

    @Test("A match on a price says both")
    func summary() async {
        #expect(await judged("price under $300", ["Price: $349.99"], ["Price: $279.99"])?.summary == "$279.99, was $349.99")
    }

    @Test("A limit already met is said at once")
    func baseline() async throws {
        let read = await PageWatchJudging.condition(for: "price under $300", calls: PageWatchWords.calls)
        let result = await PageWatchJudging.judgeBaseline(try #require(read.condition), lines: ["Shoes", "Price: $279.99"], calls: PageWatchWords.calls)
        #expect(result.judgement == .answer(PageWatchAnswer(matches: true, summary: "Price: $279.99")))
    }

    @Test("Words match the line that has most of them, never its contrary", arguments: [
        ("back in stock", "In stock - ships within 24 hours", true),
        ("back in stock", "Still out of stock", false),
        ("quand les billets sont disponibles", "Billets disponibles ici", true),
        ("quand les billets sont disponibles", "Billets indisponibles", false),
        ("tickets for the Lyon concert", "Concert in Lyon: ticket sale opens", true),
        ("tickets for the Lyon concert", "Concert in Paris", false),
        ("when it is out of stock", "Out of stock", true),
    ])
    func words(lookFor: String, new: String, matches: Bool) async {
        let answer = await judged(lookFor, ["Shoes"], ["Shoes", new])
        #expect(answer?.matches == matches)
        #expect(answer?.summary == new)
    }

    @Test("Any change is one but of a date, a clock or a counter", arguments: [
        (["Updated 5 minutes ago"], ["Updated 1 hour ago"], false),
        (["1,204 views"], ["1,311 views"], false),
        (["Il y a 3 jours"], ["Il y a 4 jours"], false),
        (["$349.99"], ["$279.99"], true),
        (["Chapter 1"], ["Chapter 1", "A new chapter is out"], true),
    ])
    func anyChange(old: [String], new: [String], matches: Bool) async {
        #expect(await judged("", old, new)?.matches == matches)
    }

    @Test("A line that went is a change too")
    func gone() async { #expect(await judged("", ["Sale", "Until Sunday only for members"], ["Sale"])?.summary == "No longer there: Until Sunday only for members") }
}
