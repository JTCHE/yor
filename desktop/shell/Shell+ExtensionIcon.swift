import CraCore
import Foundation

/// A pinned extension's button as the person wants it (ExtensionStore.setIconStyle).
struct ExtensionIconLook: Encodable, Equatable {
    var mono: Bool?
    var symbol: String?
    var image: String?
}

extension Shell {
    private static var pictures: URL { AppPaths.supportDir.appendingPathComponent("Extension Icons", isDirectory: true) }

    var extensionIcons: [String: ExtensionIconLook]? {
        guard !extensions.icons.isEmpty else { return nil }
        return extensions.icons.mapValues { icon in
            .init(mono: icon.monochrome ? true : nil, symbol: icon.symbol, image: icon.imageFile.flatMap { try? Data(contentsOf: Self.pictures.appendingPathComponent($0)) }.flatMap(Self.picture))
        }
    }

    /// `picture`: what Choose Image… brought, drawn by the interface.
    func change(iconOf id: String, _ action: String, picture: String?) -> Bool {
        let old = extensions.icons[id] ?? .init()
        var next: DesktopExtensionIcon
        if action == DesktopExtensionIcon.image {
            guard let data = picture.flatMap({ Data(base64Encoded: $0) }), DesktopIcon.isStoredPicture(data) else { return false }
            let name = DesktopExtensionIcon.file(for: id, turn: UUID().uuidString)
            do {
                try FileManager.default.createDirectory(at: Self.pictures, withIntermediateDirectories: true)
                try data.write(to: Self.pictures.appendingPathComponent(name), options: .atomic)
            } catch { return false }
            next = .init(monochrome: old.monochrome, imageFile: name)
        } else {
            guard let after = old.after(action) else { return false }
            next = after
        }
        if let file = old.imageFile, file != next.imageFile { try? FileManager.default.removeItem(at: Self.pictures.appendingPathComponent(file)) }
        for window in shared.windows.values { window.extensions.icons[id] = next == .init() ? nil : next }
        shared.extensionIconsFile.save(extensions.icons)
        return true
    }
}
