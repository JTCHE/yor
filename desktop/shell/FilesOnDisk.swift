import CraCore
import Foundation
import Observation

/// Whether the lists' files are still there and may be read, asked off the main thread: a folder of a network or a cloud
/// can take minutes to say so, and the window would stand still with it. Until the answer comes a file is taken for there,
/// and not to be opened.
@MainActor
@Observable
final class FilesOnDisk {
    static let shared = FilesOnDisk()

    private var known: [String: FolderFiles.OnDisk] = [:]
    @ObservationIgnored private var waiting: Set<String> = []
    @ObservationIgnored private var reads = false

    func state(_ path: String) -> FolderFiles.OnDisk {
        if let state = known[path] { return state }
        ask([path])
        return .away
    }
    func exists(_ path: String) -> Bool { state(path) != .gone }

    /// What the disk's own folder just said, or a download's end.
    func learn(_ states: [String: FolderFiles.OnDisk]) {
        let new = known.merging(states) { $1 }
        if new != known { known = new }
    }

    /// Asks again about those asked about so far: a list opens, or a second went by with it open.
    func refresh() { ask(known.keys) }

    private func ask(_ paths: some Sequence<String>) {
        waiting.formUnion(paths)
        guard !reads, !waiting.isEmpty else { return }
        reads = true
        // What asks is building the state, which nothing may change meanwhile.
        Task { @MainActor in
            let paths = waiting
            waiting = []
            learn(await Task.detached(priority: .userInitiated) { Dictionary(uniqueKeysWithValues: paths.map { ($0, FolderFiles.onDisk($0)) }) }.value)
            reads = false
            ask([])
        }
    }
}
