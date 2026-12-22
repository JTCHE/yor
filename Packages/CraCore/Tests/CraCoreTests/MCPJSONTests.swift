import Foundation
import Testing
@testable import CraCore

@Suite("What agents' orders are written with")
struct MCPJSONTests {
    /// A click's place: on Linux and Windows it threw, and nothing an agent clicked was clicked.
    @Test func aPointIsWritten() throws {
        let point = CGPoint(x: 12.5, y: 40)
        let data = try MCPJSON.data(withJSONObject: ["type": "mouseMoved", "x": point.x, "y": point.y, "at": [["x": point.x]], "on": true, "n": 3] as [String: Any], options: [.sortedKeys])
        #expect(String(decoding: data, as: UTF8.self) == #"{"at":[{"x":12.5}],"n":3,"on":true,"type":"mouseMoved","x":12.5,"y":40}"#)
    }
}
