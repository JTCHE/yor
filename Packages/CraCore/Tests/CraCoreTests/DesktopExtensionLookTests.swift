import CraCore
import Foundation
import Testing

@Suite struct DesktopExtensionLookTests {
    @Test func arcsLookIsNotTold() {
        #expect(DesktopExtensionLook(AppSettings(), offset: .init()) == nil)
    }

    @Test func aDraggedPopupKeepsItsPlaceInArcsWindowOnly() {
        var settings = AppSettings()
        let offset = DesktopExtensionLook.Offset(x: -40, y: 12)
        #expect(DesktopExtensionLook(settings, offset: offset).map { [$0.x, $0.y] } == [-40, 12])
        settings.extensionPopupsAttachedToIcon = true
        let look = DesktopExtensionLook(settings, offset: offset)
        #expect(look?.popover == true && look?.x == nil && look?.headerAbove == nil)
        settings.extensionPopupsAttachedToIcon = false
        settings.sidePanelHeaderAbove = true
        #expect(DesktopExtensionLook(settings, offset: .init())?.headerAbove == true)
    }

    @Test func aPressOnItsTitleBarIsNoNewPlace() {
        let kept = DesktopExtensionLook.Offset(x: 30, y: 0)
        #expect(kept.dropped(x: 32, y: 3) == kept)
        #expect(kept.dropped(x: 0.4, y: 0) == .init())
        #expect(kept.dropped(x: 80.6, y: -9.5) == .init(x: 81, y: -10))
        #expect(kept.dropped(x: .nan, y: 0) == kept && kept.dropped(x: 1e9, y: 0) == kept)
    }

    @Test func settingsHasBothSwitches() {
        let settings = AppSettings()
        let sections = DesktopSettings.sections(.extensions, settings)
        #expect(sections.map(\.title) == ["Popups", "Side panels"])
        #expect(sections.flatMap(\.rows).map(\.id) == ["extensionPopupsAttachedToIcon", "sidePanelHeaderAbove"])
        #expect(DesktopSettings.setting("extensionPopupsAttachedToIcon", to: "on", in: settings)?.extensionPopupsAttachedToIcon == true)
        #expect(DesktopSettings.setting("sidePanelHeaderAbove", to: "on", in: settings)?.sidePanelHeaderAbove == true)
    }
}
