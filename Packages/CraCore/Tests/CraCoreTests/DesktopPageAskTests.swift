import CraCore
import Testing

@Suite struct DesktopPageAskTests {
    /// navigator.share where the system has no panel for it: who asks, what is shared, and its ways out.
    @Test func aPageShares() throws {
        let ask = try #require(DesktopPageAsk(n: 4, kind: 3, title: "a.test", message: "Look\nhttps://a.test/crab", prompt: "A crab"))
        #expect(ask.dialog.title == "Share from a.test" && ask.dialog.message == "A crab\nLook\nhttps://a.test/crab")
        #expect(ask.way(button: 0) == .copy("Look\nhttps://a.test/crab"))
        #expect(ask.way(button: 1) == .mail("mailto:?subject=A%20crab&body=Look%0Ahttps%3A%2F%2Fa.test%2Fcrab"))
        #expect(ask.way(button: 2) == nil)
        #expect(DesktopPageAsk(n: 1, kind: 0, title: "a.test says", message: "", prompt: "")?.way(button: 0) == nil)
        #expect(try #require(DesktopPageAsk(n: 4, kind: 3, title: "a.test", message: String(repeating: "x", count: 5000), prompt: "")).dialog.message.count == 401)
    }

    @Test func aPagesDialogsHaveTheButtonsAndFieldOfTheirKind() throws {
        let alert = try #require(DesktopPageAsk(n: 1, kind: 0, title: "a.test says", message: "Hi", prompt: "")).dialog
        #expect(alert.actions.buttons.map(\.title) == ["OK"] && alert.input == nil && alert.message == "Hi" && alert.title == "a.test says")
        let confirm = try #require(DesktopPageAsk(n: 1, kind: 1, title: "a.test says", message: "Sure?", prompt: "")).dialog
        #expect(confirm.actions.buttons.map(\.title) == ["OK", "Cancel"] && confirm.input == nil)
        let prompt = try #require(DesktopPageAsk(n: 1, kind: 2, title: "a.test says", message: "Name?", prompt: "Crab")).dialog
        #expect(prompt.input == "Crab" && !prompt.requiresInput && prompt.takes(0, input: "", held: false))
        #expect([0, 1, nil].map { DesktopPageAsk.answer(button: $0) } == ["ok", "cancel", "cancel"])
    }

    @Test func oneNobodyIsNamedForStaysChromiums() {
        #expect(DesktopPageAsk(n: 1, kind: 0, title: "", message: "Your password?", prompt: "") == nil)
        #expect(DesktopPageAsk(n: 1, kind: 4, title: "a.test says", message: "", prompt: "") == nil)
    }

    @Test func savePasswordIsArcsSheet() {
        let look = DesktopDialog.savePassword(PasswordSavePrompt(host: "a.test")).look(held: false)
        #expect(look.title == "Save password for a.test?" && look.icon == .passwordKey)
        #expect(look.buttons.map(\.title) == ["Never on this site", "No", "Save"] && look.buttons.map(\.leading) == [true, false, false])
    }

    @Test func secureDNSReadsAndWritesWhatChromiumHolds() throws {
        var dns = DesktopSecureDNS(prefs: .init(mode: "automatic", templates: ""), isManaged: false)
        #expect(dns.rows.count == 1 && dns.rows[0].value == "automatic")
        #expect(dns.rows[0].options?.map(\.title).suffix(2) == ["DNS4EU (Protective)", "Custom…"])
        let quad9 = try #require(SecureDNSProvider.all.first { $0.name.hasPrefix("Quad9") })
        let picked = dns.pick(quad9.template, in: DesktopSecureDNS.row)
        #expect(picked == SecureDNSPrefs(mode: "secure", templates: quad9.template))
        dns.holds(try #require(picked), managed: false, asked: picked)
        #expect(dns.rows[0].value == quad9.template && dns.rows[0].detail == "Encrypted through dns.quad9.net. If it’s down, pages don’t load." && dns.problem == nil)
    }

    @Test func customAsksForItsAddressBeforeAnythingChanges() throws {
        var dns = DesktopSecureDNS(prefs: .init(mode: "off", templates: ""), isManaged: false)
        #expect(dns.pick("custom", in: DesktopSecureDNS.row) == nil)
        #expect(dns.rows.map(\.id) == [DesktopSecureDNS.row, DesktopSecureDNS.customRow] && dns.rows[0].value == "custom")
        #expect(dns.pick("http://dns.test", in: DesktopSecureDNS.customRow) == nil)
        #expect(dns.problem?.hasPrefix("Enter one or more https://") == true)
        let typed = dns.pick("https://dns.test/me{?dns}", in: DesktopSecureDNS.customRow)
        #expect(typed == SecureDNSPrefs(mode: "secure", templates: "https://dns.test/me{?dns}") && dns.problem == nil)
        dns.holds(try #require(typed), managed: false, asked: typed)
        #expect(!dns.editsCustom && dns.rows.count == 2 && dns.rows[1].value == "https://dns.test/me{?dns}")
    }

    @Test func aRefusalOrAPolicySaysSo() {
        var dns = DesktopSecureDNS(prefs: .init(mode: "automatic", templates: ""), isManaged: false)
        let off = dns.pick("off", in: DesktopSecureDNS.row)
        dns.holds(dns.prefs, managed: false, asked: off)
        #expect(dns.problem == "Cra couldn’t change secure DNS." && dns.rows[0].value == "automatic")
        dns.holds(.init(mode: "off", templates: ""), managed: true, asked: nil)
        #expect(dns.rows[0].busy == true && dns.rows[0].detail.hasPrefix("Set by your organization. ") && dns.pick("automatic", in: DesktopSecureDNS.row) == nil)
    }
}
