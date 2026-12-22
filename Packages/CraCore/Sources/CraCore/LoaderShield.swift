import Foundation

/// Where Ad-Shield's failure handler runs on Windows and Linux (resources/blocklist/chromium/adshield.js): only for rules
/// that block its loader across sites, and on no site they let it load. The Mac's helper extension decides the same
/// (`loaderSettings` in chromium/filters.js).
public struct LoaderShield: Codable, Equatable, Sendable {
    static let host = "html-load.com"

    /// The domains it runs on, their subdomains too; nil: everywhere.
    public var only: [String]?
    /// Domains it never runs on, with their subdomains.
    public var except: [String]
    /// The paused sites, those hosts alone.
    public var paused: [String]

    /// Nil: nowhere.
    public init?(rules: [DesktopNetworkRules.Rule], paused: [String]) {
        var except = Set<String>(), only: Set<String>?, blocks = false
        func within(_ host: String, _ root: String) -> Bool { host == root || host.hasSuffix("." + root) }
        for rule in rules {
            let c = rule.condition
            if rule.action.type == "allowAllRequests" {
                // An exception for whole pages with no host can't be kept to its pages here.
                guard let hosts = c.requestDomains, !hosts.isEmpty else { return nil }
                except.formUnion(hosts)
                continue
            }
            if c.domainType == "firstParty" || c.resourceTypes.map({ !$0.contains("script") }) == true || c.excludedResourceTypes?.contains("script") == true { continue }
            let names = c.requestDomains?.contains(Self.host) == true
            if rule.action.type == "allow", names || c.urlFilter?.hasPrefix("||\(Self.host)/") == true {
                if let pages = c.initiatorDomains, !pages.isEmpty {
                    except.formUnion(pages)
                } else {
                    guard let roots = c.excludedInitiatorDomains, !roots.isEmpty else { return nil }
                    guard let before = only else {
                        only = Set(roots)
                        continue
                    }
                    var both = Set<String>()
                    for a in before { for b in roots { if within(a, b) { both.insert(a) } else if within(b, a) { both.insert(b) } } }
                    only = both
                    continue
                }
            }
            if rule.action.type == "block", names, c.urlFilter == nil, c.initiatorDomains == nil, c.excludedInitiatorDomains == nil { blocks = true }
        }
        guard blocks, only?.isEmpty != true else { return nil }
        (self.only, self.except, self.paused) = (only?.sorted(), except.sorted(), paused.sorted())
    }

    public func runs(on host: String) -> Bool {
        func under(_ roots: [String]) -> Bool { roots.contains { host == $0 || host.hasSuffix("." + $0) } }
        return !paused.contains(host) && !under(except) && (only.map(under) ?? true)
    }

    /// `script` on those pages, not in their frames.
    public func script(_ script: String) -> String {
        guard let data = try? JSONEncoder().encode([only ?? [], except, paused]) else { return "" }
        return "((o,e,p)=>{const h=location.hostname,u=l=>l.some(r=>h===r||h.endsWith('.'+r));"
            + "if(window!==top||!/^https?:$/.test(location.protocol)||p.includes(h)||u(e)||o.length&&!u(o))return;\n" + script + "\n})(..." + String(decoding: data, as: UTF8.self) + ")"
    }
}
