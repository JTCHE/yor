@testable import CraCore
import Foundation
import Testing

struct DesktopSmileyTests {
    @Test(.bug("https://github.com/crabrowser/cra/issues/2156")) func theInterfaceHasTheMacsFace() throws {
        let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../../desktop/ui/src/smiley.json").standardizedFileURL
        if ProcessInfo.processInfo.environment["CRA_UPDATE_LOOK"] != nil { try DesktopSmiley.json.write(to: file, atomically: true, encoding: .utf8) }
        #expect(try String(contentsOf: file, encoding: .utf8) == DesktopSmiley.json)
        struct Face: Decodable { var fps: Double; var poses: [[Double]] }
        let face = try JSONDecoder().decode(Face.self, from: Data(DesktopSmiley.json.utf8))
        #expect(face.poses.count == 241 && face.poses.first == [0, 0, 0, 1, 1] && face.poses.last == [0, 0, 0, 1, 1])
        #expect(face.poses[60][3] == 0, "both eyes shut a second in")
    }
}
