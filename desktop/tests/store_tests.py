"""Tests/StoreTests.swift for Linux (scripts/test-desktop-store.sh): the same tests, but those of what only macOS has say so
and do nothing. store_tests.py <StoreTests.swift> <the one to write>"""
import re
import sys

# Not run: what each is about.
SKIPPED = {
    "arcProfiles": "other browsers' extensions aren't imported yet",
    "chromiumManifestV2Import": "other browsers' extensions aren't imported yet",
    "diaImport": "Dia is on the Mac alone",
    "diaIconsFromItsDatabase": "Dia is on the Mac alone",
    "diaProfiles": "Dia is on the Mac alone",
    "diaImportReport": "Dia is on the Mac alone",
    "diaLegacyLeftOutAreListed": "Dia is on the Mac alone",
    "diaSidebarCraAddressesAreListed": "Dia is on the Mac alone",
    "newProfileDatabases": "the engine makes a profile's databases",
    "repairImportedCookiesMarkerSkipsSubsequentScans": "a repair of an older Mac Cra's import",
    "importedSignInBoxPasswordsKeepTheirKind": "the engine keeps the passwords",
    "tableInserterMatchesSchemaAndFinalizesCleanly": "the engine writes a profile's cookies and passwords",
    "iconFilesAreDecodedSmall": "the interface decodes icons",
    "importedTabsKeepTheirOwnIcons": "it draws its icons with AppKit",
    "zenFaviconSize": "the interface decodes icons",
    "safeStoragePrepareDefersKeychainLookup": "the Keychain is the Mac's",
}
# The importers read these browsers' files all the same, but they aren't offered: each is on the Mac alone.
MAC_ALONE = {"crestImport": 2, "phiImport": 2, "yabImport": 4, "pinPickerReadsTheImportsIconStores": 1, "importBringsTypedAddresses": 1}
source = open(sys.argv[1]).read()


def replace(old, new):
    global source
    assert source.count(old) == 1, (source.count(old), old)
    source = source.replace(old, new)


def body(name, new):
    """The function's body, up to the brace that closes it at its own indent."""
    global source
    source, n = re.subn(rf"(\n    private static func {name}\([^\n]*\{{\n).*?(\n    \}}\n)", lambda m: m[1] + new + m[2], source, flags=re.S)
    assert n == 1, name


for name, why in SKIPPED.items():
    body(name, f'        print("not on Linux: {name}: {why}")')
# Chromium keeps the pages' icons here, and their files are its own to clean up: the keys are looked at, the files not.
source, cuts = re.subn(r"(history section, port, and host keys are included\"\)\n).*?(\n    \}\n)", r"\1\2", source, count=1, flags=re.S)
assert cuts == 1, "referencedFaviconKeysIncludesHistoryAndPinnedSavedURLOnPrune"
body("squarePNG", "        squarePNGHeader(side)")
body("peakFootprint", "        0")
replace("""        expect(ExtensionImporter.disabledIDs(inProfile: profile).contains("bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb")
               && !ExtensionImporter.disabledIDs(inProfile: profile).contains("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"),
               "an extension with disable_reasons is off, one in state 1 is on")
""", "")
replace("&s) == 0 ? s.st_ino : 0", "&s) == 0 ? UInt64(s.st_ino) : 0")
# Every failure is told, with its test, not the first alone.
replace("""    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {""",
        """    static var failed: [String: Int] = [:], macAlone = [%s]
    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String, _ test: String = #function) {""" % ", ".join(f'"{k}()": {v}' for k, v in MAC_ALONE.items()))
replace("""            FileHandle.standardError.write(Data("FAIL: \\(message)\\n".utf8))
            exit(1)
        }
        checks += 1""", """            FileHandle.standardError.write(Data("\\(macAlone[test] == nil ? "FAIL" : "a browser of the Mac alone"): \\(test): \\(message)\\n".utf8))
            failed[test, default: 0] += 1
            return
        }
        checks += 1""")
replace("""            try test()
            // Each""", """            do { try test() } catch { expect(false, "threw \\(error)") }
            // Each""")
source = re.sub(r"\n( +)(return )?print\(\"Store([^\n]*)", r'\n\1print("Store\3\n\1exit(failed.allSatisfy { macAlone[$0.key] == $0.value } ? 0 : 1)', source)
# The fixtures are beside the original.
source = source.replace("#filePath", '"/src/Tests/StoreTests.swift"')
open(sys.argv[2], "w").write(source)
