import Foundation
import Testing
@testable import CraCore

/// As chromium/filters.js decides for the Mac's helper extension.
@Suite struct LoaderShieldTests {
    private func shield(_ lines: [String], domains: [String] = ["html-load.com"], paused: [String] = []) -> LoaderShield? {
        LoaderShield(rules: DesktopNetworkRules.compile(domains: domains, lines: lines), paused: paused)
    }

    @Test func runsWhereTheLoaderIsBlocked() throws {
        let everywhere = try #require(shield([]))
        #expect(everywhere.only == nil && everywhere.runs(on: "news.example"))
        #expect(shield([], domains: ["ads.example"]) == nil)
        #expect(shield([], domains: []) == nil)
        #expect(try #require(shield(["||html-load.com^"], domains: [])).runs(on: "news.example"))
    }

    @Test func leavesPausedAndExceptedSites() throws {
        let found = try #require(shield(["@@||html-load.com^$domain=news.example"], paused: ["shop.example"]))
        #expect(!found.runs(on: "news.example") && !found.runs(on: "www.news.example"))
        // A pause is for its exact host.
        #expect(!found.runs(on: "shop.example") && found.runs(on: "www.shop.example"))
        #expect(found.runs(on: "other.example"))
    }

    @Test func anExceptionForEverySiteTurnsItOff() { #expect(shield(["@@||html-load.com^"]) == nil) }

    @Test func anExceptionButOnSomeSitesKeepsThose() throws {
        let one = try #require(shield(["@@||html-load.com^$domain=~news.example"]))
        #expect(one.only == ["news.example"])
        #expect(one.runs(on: "a.news.example") && !one.runs(on: "other.example"))
        #expect(shield(["@@||html-load.com^$domain=~news.example", "@@||html-load.com/loader.js$domain=~other.example"]) == nil)
        let both = try #require(shield(["@@||html-load.com^$domain=~news.example", "@@||html-load.com/loader.js$domain=~a.news.example"]))
        #expect(both.only == ["a.news.example"])
    }

    @Test func aPageExceptionKeepsOutOfItsPages() throws {
        let found = try #require(shield(["@@||bank.example^$document"]))
        #expect(!found.runs(on: "bank.example") && !found.runs(on: "www.bank.example") && found.runs(on: "news.example"))
    }

    @Test func theScriptCarriesItsLists() throws {
        let script = try #require(shield([], paused: ["shop.example"])).script("RUN()")
        #expect(script.contains("\nRUN()\n") && script.hasSuffix(#"(...[[],[],["shop.example"]])"#))
    }
}
