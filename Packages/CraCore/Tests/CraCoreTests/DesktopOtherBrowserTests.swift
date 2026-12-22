import CraCore
import Testing

@Suite struct DesktopOtherBrowserTests {
    @Test func whatTheDesktopSays() {
        #expect(DesktopOtherBrowser.entry(answered: "firefox.desktop\n", own: "cra.desktop") == "firefox.desktop")
        for none in ["cra.desktop", "", ".desktop", "../x.desktop", "-h.desktop", "unknown"] { #expect(DesktopOtherBrowser.entry(answered: none, own: "cra.desktop") == nil) }
    }

    @Test func itsNameIsItsEntrys() {
        #expect(DesktopOtherBrowser.places(of: "a.desktop", home: "/home/me", environment: ["XDG_DATA_DIRS": "/one:/two"]) ==
                ["/home/me/.local/share/applications/a.desktop", "/one/applications/a.desktop", "/two/applications/a.desktop"])
        #expect(DesktopOtherBrowser.places(of: "a.desktop", home: "/h", environment: ["XDG_DATA_HOME": "/d", "XDG_DATA_DIRS": ""]).count == 3)
        #expect(DesktopOtherBrowser.name(inEntry: "# x\n[Desktop Entry]\nGenericName=Web Browser\nName[fr]=Renard\nName = Firefox\n[Desktop Action new]\nName=New Window\n") == "Firefox")
        #expect(DesktopOtherBrowser.name(inEntry: "[Desktop Action new]\nName=New Window\n") == nil)
        #expect(DesktopOtherBrowser.name(progID: "FirefoxURL-308046B0AF4A39CB") == "Firefox" && DesktopOtherBrowser.name(progID: "MSEdgeHTM") == "Microsoft Edge")
        #expect(DesktopOtherBrowser.name(progID: "Something") == nil)
    }
}
