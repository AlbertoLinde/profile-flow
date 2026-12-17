import Foundation

struct RuleStore {
    struct Backup: Codable {
        let version: Int
        let profiles: [String: String]
        let rules: [Rule]
    }
    private struct Override: Codable {
        var displayName: String
        var colorHex: String
        var isVisible: Bool
        var order: Int
    }
    private let directory: URL

    init(directory: URL? = nil) {
        self.directory = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ProfileFlow", isDirectory: true)
    }

    private func read<T: Decodable>(_ name: String, or fallback: T) throws -> T {
        let url = directory.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: url.path) else { return fallback }
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
    }

    private func write<T: Encodable>(_ value: T, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(value).write(to: url, options: .atomic)
    }

    func loadRules() throws -> [Rule] {
        let rules: [Rule] = try read("rules.json", or: [])
        return rules.sorted { $0.date > $1.date }
    }

    func saveRules(_ rules: [Rule]) throws {
        try write(rules, to: directory.appendingPathComponent("rules.json"))
    }

    func merge(_ detected: [BrowserProfile]) throws -> [BrowserProfile] {
        let overrides: [String: Override] = try read("profiles.json", or: [:])
        return detected.map { profile -> BrowserProfile in
            var p = profile
            if let saved = overrides[p.id] {
                p.displayName = saved.displayName
                p.isVisible = saved.isVisible
                p.colorHex = saved.colorHex
                p.order = saved.order
            } else {
                p.order += overrides.count
            }
            return p
        }.sorted { ($0.order, $0.id) < ($1.order, $1.id) }
    }

    func saveProfiles(_ profiles: [BrowserProfile]) throws {
        // Retain overrides for a disconnected volume or temporarily unavailable browser.
        var overrides: [String: Override] = try read("profiles.json", or: [:])
        for p in profiles {
            overrides[p.id] = Override(displayName: p.displayName, colorHex: p.colorHex,
                                       isVisible: p.isVisible, order: p.order)
        }
        try write(overrides, to: directory.appendingPathComponent("profiles.json"))
    }

    func exportRules(_ rules: [Rule], profiles: [BrowserProfile], to url: URL) throws {
        let names = Dictionary(profiles.map { ($0.id, $0.displayName) }, uniquingKeysWith: { first, _ in first })
        try write(Backup(version: 1, profiles: names, rules: rules), to: url)
    }

    // The caller commits the returned snapshot like any other edit.
    func importRules(from url: URL, existing: [Rule]) throws -> [Rule] {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        let imported: [Rule]
        if let backup = try? decoder.decode(Backup.self, from: data) {
            guard backup.version == 1 else { throw CocoaError(.fileReadCorruptFile) }
            imported = backup.rules
        } else {
            imported = try decoder.decode([Rule].self, from: data)
        }
        var result = existing
        var ids = Set(existing.map(\.id))
        for rule in imported where ids.insert(rule.id).inserted {
            guard !rule.profileID.isEmpty, rule.type.normalized(rule.pattern) != nil else {
                throw CocoaError(.fileReadCorruptFile)
            }
            result.append(rule)
        }
        return result.sorted { $0.date > $1.date }
    }
}
