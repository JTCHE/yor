import Foundation
import Testing
@testable import CraCore

/// Tidy Tabs without a model (Yor): groups by the tabs' subject, the kind of site and the site.
struct TidyTabsRulesTests {
    private func tabs(_ list: [(String, String)]) -> [TidyTabs.Tab] { list.map { .init(id: UUID(), title: $0.0, host: $0.1) } }
    private func groups(_ list: [(String, String)], existing: [String] = []) -> [String: [Int]] {
        let had = existing.map { TidyTabs.ExistingGroup(id: UUID(), name: $0) }
        return Dictionary(uniqueKeysWithValues: TidyTabs.ruleProposals(tabs(list), existingGroups: had).map { ($0.name, $0.tabs) })
    }

    @Test func aSubjectAcrossSitesIsOneGroup() {
        #expect(groups([
            ("toaster - Google Search", "www.google.com"),
            ("Team standup notes", "docs.google.com"),
            ("toaster reviews wirecutter", "www.nytimes.com"),
            ("Amazon.com: 4-Slice Toasters", "www.amazon.com"),
            ("Lofi beats to study to", "www.youtube.com"),
            ("The Alps in winter", "www.youtube.com"),
        ]) == ["Toaster": [0, 2, 3], "YouTube": [4, 5]])
    }

    @Test func aSubjectIsNamedByAllTheWordsItsTabsShare() {
        #expect(groups([("New York Marathon 2026 route", "nyrr.org"), ("Hotels near the New York Marathon", "booking.com")])
            == ["New York Marathon": [0, 1]])
        #expect(groups([("vol pas cher pour le Japon", "kayak.fr"), ("Que voir au Japon ?", "routard.com")]) == ["Japon": [0, 1]])
    }

    @Test func wordsThatSayNothingMakeNoGroup() {
        #expect(groups([("The best guide for your home", "one.org"), ("Best home guide 2026", "two.org"),
                        ("Accueil - meilleur prix", "trois.fr"), ("Meilleur prix - Accueil", "quatre.fr")]).isEmpty)
    }

    @Test func aKindOfSiteHasOneGroupAndASingleSiteItsOwnName() {
        #expect(groups([("Fix the build", "github.com"), ("Swift arrays", "stackoverflow.com"), ("Chair", "www.ikea.com"),
                        ("Lamp", "www.amazon.co.uk"), ("Inbox (3)", "mail.google.com")])
            == ["Development": [0, 1], "Shopping": [2, 3]])
        #expect(groups([("Fix the build", "github.com"), ("Release notes", "github.com"), ("Rain", "weather.example.net")])
            == ["GitHub": [0, 1]])
    }

    @Test func aCrowdOfOneSiteStandsBesideItsKind() {
        let videos = (0..<4).map { ("Clip \($0)", "www.youtube.com") }
        #expect(groups(videos + [("Dark", "netflix.com"), ("Loki", "disneyplus.com")]) == ["YouTube": [0, 1, 2, 3], "Videos": [4, 5]])
    }

    @Test func aSiteTheListDoesNotKnowGroupsByItsAddress() {
        #expect(groups([("Soup", "www.recipes-of-anna.org"), ("Bread", "recipes-of-anna.org"), ("Rain", "weather.example.net")])
            == ["recipes-of-anna.org": [0, 1]])
    }

    @Test func aGroupTodayHasTakesItsTabsEvenOne() {
        #expect(groups([("Toaster oven recall", "cpsc.gov"), ("Chair", "ikea.com"), ("Rain", "weather.example.net")],
                       existing: ["Toasters", "Shopping", ""]) == ["Toasters": [0], "Shopping": [1]])
        // Through `plan`, that joins the group and makes no second one.
        let shopping = TidyTabs.ExistingGroup(id: UUID(), name: "shopping")
        let plan = TidyTabs.plan(TidyTabs.ruleProposals(tabs([("Chair", "ikea.com")]), existingGroups: [shopping]), tabCount: 1, existingGroups: [shopping])
        #expect(plan == .init(newGroups: [], joins: [shopping.id: [0]]))
    }

    @Test func mailIsNeverPartOfASubject() {
        #expect(groups([("Japon - Inbox", "mail.google.com"), ("Japon", "routard.com")]).isEmpty)
    }

    @Test func kindsAreNamedInThePersonsLanguage() {
        let found = TidyTabs.ruleProposals(tabs([("Chair", "ikea.com"), ("Lamp", "amazon.fr")]), existingGroups: []) { $0 == .shopping ? "Achats" : "" }
        #expect(found.map(\.name) == ["Achats"])
    }

    @Test func sitesAreKnownInEveryCountryAndByTheirLongestAddress() {
        #expect(TidyTabs.kind(host: "www.amazon.co.uk") == .shopping)
        #expect(TidyTabs.kind(host: "music.youtube.com") == .music)
        #expect(TidyTabs.kind(host: "m.youtube.com") == .video)
        #expect(TidyTabs.kind(host: "docs.google.com") == .documents)
        #expect(TidyTabs.kind(host: "www.google.fr") == .search)
        #expect(TidyTabs.kind(host: "amazon.phishing.example") == nil)
        #expect(TidyTabs.kind(host: "") == nil)
    }

    @Test func everyTabIsInAtMostOneGroupAndTheSameTabsMakeTheSameGroups() {
        let list = (0..<60).map { ("Subject \($0 % 7) alpha\($0 % 5)x beta\($0 % 3)y", ["github.com", "ikea.com", "a\($0).org", "bbc.com"][$0 % 4]) }
        let input = tabs(list)
        let first = TidyTabs.ruleProposals(input, existingGroups: [])
        #expect(first.flatMap(\.tabs).count == Set(first.flatMap(\.tabs)).count)
        #expect(first.allSatisfy { $0.tabs.count >= 2 && !$0.name.isEmpty && $0.name.count <= TidyTabs.maximumNameLength })
        for _ in 0..<5 { #expect(TidyTabs.ruleProposals(input, existingGroups: []) == first) }
    }
}
