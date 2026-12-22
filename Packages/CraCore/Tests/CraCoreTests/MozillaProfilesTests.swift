#if !canImport(Darwin)
@testable import CraCore
import Foundation
import Testing

@Suite struct MozillaProfilesTests {
    @Test func everyProfileIsNamedOnceTheInstallsFirst() {
        let profiles = """
        [Profile1]\r\nName=Default Profile\r\nIsRelative=1\r\nPath=Profiles/first.Default Profile\r\nDefault=1\r\n
        [InstallAAAA]\r\nDefault=Profiles/empty.default\r\nLocked=1\r\n
        [InstallBBBB]\r\nDefault=Profiles/used.release\r\n
        [Profile0]\r\nName=elsewhere\r\nIsRelative=0\r\nPath=D:\\Zen\\mine\r\n
        [General]\r\nVersion=2\r\n
        """
        #expect(MozillaProfiles.folders(profiles: profiles, installs: "[CCCC]\r\nDefault=Profiles/used.release\r\n[DDDD]\r\nDefault=Profiles/alone\r\n", windows: true)
            == ["Profiles/empty.default", "Profiles/used.release", "Profiles/alone", "Profiles/first.Default Profile", "D:/Zen/mine"])
        #expect(MozillaProfiles.folders(profiles: "[Profile0]\nPath=a\\b", windows: false) == ["a\\b"])
        #expect(MozillaProfiles.folders(profiles: "").isEmpty)
    }

    @Test func theOneWrittenToLastIsInUse() {
        let date = Date(timeIntervalSince1970: 1000)
        #expect(MozillaProfiles.inUse([("empty", date), ("used", date + 60), ("old", date - 60)]) == "used")
        #expect(MozillaProfiles.inUse([("first", date), ("second", date)]) == "first")
        #expect(MozillaProfiles.inUse([(folder: String, written: Date)]()) == nil)
    }
}
#endif
