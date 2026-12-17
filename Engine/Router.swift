import Foundation

struct BrowserProfile: Codable, Identifiable, Hashable {
    var id: String { browserBundleID + "|" + profileKey }
    let browserBundleID: String
    let profileKey: String
    let detectedName: String
    let account: String?
    var displayName: String
    var colorHex: String
    var isVisible: Bool
    var order: Int
    var browser: String
    var avatarURL: URL? = nil
    var appURL: URL? = nil
}

enum Origin: Codable, Hashable {
    case learned(Date), manual(Date)
}

struct Rule: Codable, Identifiable, Hashable {
    var id = UUID()
    var pattern: String
    var type: MatchType
    var profileID: String
    var enabled = true
    var origin: Origin = .manual(Date())

    var date: Date {
        switch origin {
        case .learned(let value), .manual(let value): return value
        }
    }

    var learned: Bool {
        if case .learned = origin { return true }
        return false
    }
}

enum MatchType: String, Codable, CaseIterable, Identifiable {
    case domain, subdomain, path, exact

    var id: Self { self }
    var label: String { self == .exact ? "Exact URL" : rawValue.capitalized }

    func pattern(for url: URL) -> String {
        switch self {
        case .domain: return URLRouter.domain(for: url)
        case .subdomain: return Site.host(url)
        case .path:
            let first = url.path(percentEncoded: true).split(separator: "/").first
            return Site.host(url) + (first.map { "/" + String($0) } ?? "") + "/*"
        case .exact: return String(url.absoluteString.prefix { $0 != "#" })
        }
    }

    // Accept a pasted URL or a bare host. Preserve deeper, user-edited path prefixes.
    func normalized(_ raw: String) -> String? {
        let input = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty,
              let url = URL(string: input.contains("://") ? input : "https://" + input),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              !Site.host(url).isEmpty, url.user == nil, url.password == nil else { return nil }
        switch self {
        case .domain, .subdomain: return Site.host(url)
        case .path:
            let path = url.path(percentEncoded: true)
            if path.hasSuffix("*") { return Site.host(url) + path }
            return Site.host(url) + path + (path.hasSuffix("/") ? "*" : "/*")
        case .exact: return pattern(for: url)
        }
    }
}

private enum Site {
    static func host(_ url: URL) -> String {
        var name = (url.host ?? "").lowercased()
        if name.hasSuffix(".") { name.removeLast() }
        if name.hasPrefix("www.") { name.removeFirst(4) }
        return name
    }

    // Use the same IDNA representation for PSL entries and Foundation URLs.
    static let suffixes: Set<String> = {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle.main
        #endif
        guard let file = bundle.url(forResource: "public_suffix_list", withExtension: "dat"),
              let text = try? String(contentsOf: file, encoding: .utf8) else { return [] }
        var result = Set<String>()
        for item in text.split(whereSeparator: { $0.isNewline }) where !item.hasPrefix("//") {
            if item.utf8.allSatisfy({ $0 < 128 }) { result.insert(String(item)); continue }
            let prefix = item.hasPrefix("!") ? "!" : item.hasPrefix("*.") ? "*." : ""
            if let ascii = URL(string: "https://" + String(item.dropFirst(prefix.count)))?.host {
                result.insert(prefix + ascii)
            }
        }
        return result
    }()

    static func domain(_ host: String) -> String {
        let labels = host.split(separator: ".")
        guard labels.count > 2, !host.contains(":"), !labels.allSatisfy({ UInt8($0) != nil }),
              !suffixes.isEmpty else { return host }
        var length = 1
        for n in 1...labels.count {
            let suffix = labels.suffix(n).joined(separator: ".")
            if suffixes.contains("!" + suffix) { return suffix }
            if suffixes.contains(suffix) { length = max(length, n) }
            if n < labels.count && suffixes.contains("*." + suffix) { length = n + 1 }
        }
        return labels.suffix(length + 1).joined(separator: ".")
    }
}

enum RuleMatcher {
    static func best(_ url: URL, rules: [Rule]) -> Rule? {
        let host = Site.host(url)
        guard !host.isEmpty else { return nil }
        let path = host + url.path(percentEncoded: true)
        let exact = MatchType.exact.pattern(for: url)
        var winner: Rule?
        var best = (0, 0, Date.distantPast)
        for rule in rules where rule.enabled && !rule.pattern.isEmpty {
            let key = rule.pattern
            let rank: (Int, Int, Date)
            switch rule.type {
            case .exact:
                guard key == exact else { continue }
                rank = (4, 0, rule.date)
            case .path:
                let prefix = key.hasSuffix("*") ? String(key.dropLast()) : key
                guard prefix.hasPrefix(host + "/"), path.hasPrefix(prefix) else { continue }
                rank = (3, prefix.count, rule.date)
            case .subdomain:
                guard host == key.lowercased() else { continue }
                rank = (2, 0, rule.date)
            case .domain:
                guard host == key.lowercased() || host.hasSuffix("." + key.lowercased()) else { continue }
                rank = (1, 0, rule.date)
            }
            if rank > best { winner = rule; best = rank }
        }
        return winner
    }
}

struct URLRouter {
    enum Decision: Equatable {
        case open(BrowserProfile)
        case picker(String?)
    }
    let rules: [Rule]
    let profiles: [BrowserProfile]
    let paused: Bool
    let fallbackID: String
    let lastID: String
    let unknown: Int
    let optionEnabled: Bool

    static func domain(for url: URL) -> String { Site.domain(Site.host(url)) }

    static func smartScope(for url: URL) -> MatchType {
        let host = Site.host(url)
        let generic = ["www", "m", "app", "mail", "docs", "web", "login", "support", "help", "api"]
        if host == domain(for: url) || generic.contains(String(host.split(separator: ".").first ?? "")) {
            return .domain
        }
        return .subdomain
    }

    func route(_ url: URL, sourceApp: String, modifiers: Bool) -> Decision {
        let fallback = profiles.first { $0.id == fallbackID } ?? profiles.first { $0.isVisible } ?? profiles.first
        if paused { return fallback.map(Decision.open) ?? .picker("Profile no longer found") }
        if (optionEnabled || unknown == 3) && modifiers { return .picker(nil) }
        if let match = RuleMatcher.best(url, rules: rules) {
            guard let p = profiles.first(where: { $0.id == match.profileID && $0.isVisible }) else {
                if unknown == 3, let fallback { return .open(fallback) }
                return .picker("Profile no longer found")
            }
            return .open(p)
        }
        if (unknown == 1 || unknown == 3), let p = fallback { return .open(p) }
        if unknown == 2, let p = profiles.first(where: { $0.id == lastID && $0.isVisible }) { return .open(p) }
        return .picker(nil)
    }

    func suggestion(for url: URL) -> BrowserProfile? {
        let domain = Self.domain(for: url)
        var votes = [String: Int]()
        for rule in rules where rule.enabled {
            let value = rule.type == .exact ? rule.pattern : "https://" + rule.pattern
            if let site = URL(string: value), Self.domain(for: site) == domain {
                votes[rule.profileID, default: 0] += 1
            }
        }
        return profiles.filter { $0.isVisible && votes[$0.id] != nil }.max {
            votes[$0.id, default: 0] < votes[$1.id, default: 0]
        }
    }
}

