import CraCore
import Foundation

/// Settings ▸ Extensions ▸ Live folder plugins (PluginsPane): the plugins there are, one added from a ZIP, turned off or removed.
struct PluginsState: Encodable, Equatable {
    struct Row: Encodable, Equatable {
        var id: String
        var name: String
        var version: String
        /// It came with the browser.
        var own: Bool
        var on: Bool
    }
    var rows: [Row]
    /// Only where an added one runs in a process that has nothing (PluginEngine.swift).
    var adds: Bool
    var busy: Bool?
    var problems: [String]
}

extension Shell {
    private var plugins: LiveFolderPluginStore { .shared }
    static var addsPlugins: Bool { Bundle.main.executableURL.map { LiveFolderPluginProcess.runsApart($0.deletingLastPathComponent().appendingPathComponent("YorPluginHost")) } ?? false }

    var pluginsState: PluginsState? {
        guard settingsPage == .extensions else { return nil }
        let rows = plugins.packages.sorted { $0.manifest.name < $1.manifest.name }.map { package in
            PluginsState.Row(id: package.manifest.id, name: package.manifest.name, version: package.manifest.version, own: plugins.isBundled(package), on: plugins.isEnabled(package.manifest.id))
        }
        return .init(rows: rows, adds: Self.addsPlugins, busy: plugins.reloading || pluginComes ? true : nil, problems: (pluginProblem.map { [$0] } ?? []) + plugins.failures)
    }

    /// `title` done to the plugin `url`.
    func run(plugins command: ShellCommand) -> Bool {
        guard settingsPage == .extensions, let action = command.title else { return false }
        switch action {
        case "add":
            guard Self.addsPlugins, !pluginComes else { return false }
            picksPlugin = true
            order("pickFile")
        case "reload": reloadPlugins()
        case "turn":
            guard let id = command.url, let on = command.on, plugins.packages.contains(where: { $0.manifest.id == id }) else { return false }
            Task { await LiveFolderPluginStore.shared.setEnabled(on, id: id) }
        case "remove":
            guard let package = plugins.packages.first(where: { $0.manifest.id == command.url }), !plugins.isBundled(package) else { return false }
            ask(.removePlugin(package.manifest.name)) { [weak self] n, _ in
                guard n == 0 else { return }
                Task {
                    do { try await LiveFolderPluginStore.shared.remove(package); self?.pluginProblem = nil } catch { self?.pluginProblem = error.localizedDescription }
                }
            }
        default: return false
        }
        return true
    }

    private func reloadPlugins() {
        Task {
            await LiveFolderPluginStore.shared.reload()
            await LiveFolderManager.shared.migrateFolders()
            LiveFolderManager.shared.refreshStale()
        }
    }

    /// The ZIP that was picked: what it asks for is said before it is added.
    func add(plugin path: String) {
        picksPlugin = false
        pluginComes = true
        Task {
            defer { pluginComes = false }
            do {
                let archive = try await Task.detached { try LiveFolderPluginArchive(url: URL(fileURLWithPath: path)) }.value
                ask(.addPlugin(archive.package.manifest)) { [weak self] n, _ in
                    guard n == 0 else { return }
                    Task {
                        do { try await LiveFolderPluginStore.shared.install(archive.package.directory); self?.pluginProblem = nil } catch { self?.pluginProblem = error.localizedDescription }
                    }
                }
            } catch { pluginProblem = error.localizedDescription }
        }
    }
}
