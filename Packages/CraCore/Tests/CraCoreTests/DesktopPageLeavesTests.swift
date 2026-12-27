import Foundation
import Testing
@testable import CraCore

/// "Leave site?" on Windows and Linux (DesktopPageLeaves.swift).
@Suite struct DesktopPageLeavesTests {
    private let tab = UUID(), other = UUID(), window = UUID()

    @Test func aTabClosesOnceItsPageLetsGo() {
        var leaves = DesktopPageLeaves()
        leaves.ask(.tab(tab, commandW: true), pages: [tab], window: window)
        #expect(leaves.answered(other, leaves: true) == nil)
        #expect(leaves.answered(tab, leaves: true) == .closes(.tab(tab, commandW: true), window: window))
        #expect(leaves.answered(tab, leaves: true) == nil && leaves.isEmpty)
    }

    @Test func aPageThatStaysKeepsTheTab() {
        var leaves = DesktopPageLeaves()
        leaves.ask(.tab(tab, commandW: false, fromItsMenu: true), pages: [tab, other], window: window)
        #expect(leaves.answered(tab, leaves: true) == nil)
        #expect(leaves.answered(other, leaves: false) == .stays(.tab(tab, commandW: false, fromItsMenu: true), window: window))
        #expect(leaves.isEmpty)
    }

    @Test func aSplitWaitsForEachOfItsPages() {
        var leaves = DesktopPageLeaves()
        leaves.ask(.tab(tab, commandW: true), pages: [tab, other], window: window)
        #expect(leaves.answered(other, leaves: true) == nil)
        #expect(leaves.answered(tab, leaves: true) == .closes(.tab(tab, commandW: true), window: window))
    }

    @Test func aGroupGoesOnceEveryPageInItLetsGo() {
        var leaves = DesktopPageLeaves()
        let group = UUID()
        leaves.ask(.group(group, closing: true), pages: [tab, other], window: window)
        #expect(leaves.answered(tab, leaves: true) == nil)
        #expect(leaves.answered(other, leaves: true) == .closes(.group(group, closing: true), window: window))
        leaves.ask(.group(group, closing: false), pages: [tab, other], window: window)
        #expect(leaves.answered(tab, leaves: false) == .stays(.group(group, closing: false), window: window) && leaves.isEmpty)
    }

    @Test func askedAgainItStartsOver() {
        var leaves = DesktopPageLeaves()
        let next = UUID()
        leaves.ask(.tab(tab, commandW: true), pages: [tab, other], window: window)
        #expect(leaves.answered(other, leaves: true) == nil)
        leaves.ask(.archive(tab), pages: [tab], window: next)
        #expect(leaves.answered(tab, leaves: true) == .closes(.archive(tab), window: next) && leaves.isEmpty)
    }
}
