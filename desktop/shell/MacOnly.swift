#if !canImport(Darwin)
import AppKit
import CraCore
import Foundation

// What the command bar's controller asks of parts of the Mac app that aren't here: the features are off, as on a Mac
// without them.

enum CraMetrics {
    /// Theme.swift's; DesktopLookTests holds the interface to it.
    static let commandBarWidth: CGFloat = 766
}

/// The developer bar's address edited in place: no developer bar here yet.
struct CommandBarDeveloperInput {}

/// Liquid Glass.
enum SidebarControlGlass { static let isSupported = false }

final class ReduceTransparency: Sendable {
    static let shared = ReduceTransparency()
    let isOn = false
}

/// Instant Links needs Apple Intelligence.
@MainActor
final class InstantLinksService {
    static let shared = InstantLinksService()
    func isAvailable(_ store: SidebarStore) -> Bool { false }
    func prewarm(_ store: SidebarStore) {}
}
#endif
