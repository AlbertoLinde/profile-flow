import SwiftUI
import CryptoKit
import ImageIO

// Only fetch the public site root, never the clicked path, query or fragment.
// The router and the picker presentation never wait for the icon service.
private actor Icons {
    static let shared = Icons()
    private let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("ProfileFlow/Icons", isDirectory: true)
    private let session: URLSession
    private var pending: [String: Task<Data?, Never>] = [:]
    private var misses: [String: Date] = [:]
    init() {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.timeoutIntervalForResource = 6
        config.httpMaximumConnectionsPerHost = 2
        session = URLSession(configuration: config)
    }
    func icon(_ host: String) async -> Data? {
        guard host.contains("."), !host.hasSuffix(".local"), !host.hasSuffix(".internal"),
              host.last?.isLetter == true, let root = URL(string: "https://\(host)/"),
              root.host == host, root.user == nil else { return nil }
        if let task = pending[host] { return await task.value }
        let key = SHA256.hash(data: Data(host.utf8)).map { String(format: "%02x", $0) }.joined()
        let file = directory.appendingPathComponent(key)
        if let info = try? file.resourceValues(forKeys: [.contentModificationDateKey]),
           let date = info.contentModificationDate, date.timeIntervalSinceNow > -604800,
           let data = try? Data(contentsOf: file) { return data }
        if let date = misses[host], date.timeIntervalSinceNow > -3600 { return nil }
        let task = Task { await self.fetch(root) }
        pending[host] = task
        let data = await task.value
        pending[host] = nil
        if let data {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
        } else { misses[host] = Date() }
        return data
    }
    private func bytes(_ url: URL, limit: Int) async -> Data? {
        do {
            let (stream, response) = try await session.bytes(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  response.expectedContentLength <= limit else { return nil }
            var data = Data()
            for try await byte in stream {
                if data.count >= limit { return nil }
                data.append(byte)
            }
            return data
        } catch { return nil }
    }
    private func image(_ url: URL) async -> Data? {
        guard let data = await bytes(url, limit: 524288),
              let src = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int, w <= 2048,
              let h = props[kCGImagePropertyPixelHeight] as? Int, h <= 2048 else { return nil }
        return data
    }
    private func fetch(_ root: URL) async -> Data? {
        if let data = await image(root.appendingPathComponent("favicon.ico")) { return data }
        guard let bytes = await bytes(root, limit: 524288) else { return nil }
        let html = String(decoding: bytes, as: UTF8.self)
        guard let tag = html.range(of: #"(?i)<link\b[^>]*\brel\s*=\s*['"]?(?:shortcut\s+)?icon\b[^>]*>"#, options: .regularExpression),
              let attr = html[tag].range(of: #"(?i)\bhref\s*=\s*['"][^'"]+"#, options: .regularExpression),
              let value = html[attr].split(whereSeparator: { $0 == "'" || $0 == "\"" }).last,
              let icon = URL(string: String(value), relativeTo: root)?.absoluteURL,
              icon.host == root.host, icon.scheme == "https", icon.user == nil else { return nil }
        return await image(icon)
    }
}

struct FaviconTile: View {
    @Environment(\.pf) private var t
    let host: String
    let size: CGFloat
    @State private var image: NSImage?
    var body: some View {
        let domain = URL(string: "https://" + host).map { URLRouter.domain(for: $0) } ?? host
        ZStack {
            if let image { Image(nsImage: image).resizable().scaledToFit() }
            else {
                t.favicon(domain)
                Text(String(domain.prefix(1)).uppercased()).pfFont(size * 0.47, .bold).foregroundStyle(t.white)
            }
        }.frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size == 32 ? 8 : size == 22 ? 6 : 5))
            .accessibilityHidden(true)
            .task(id: host) {
                image = nil
                if let data = await Icons.shared.icon(host.lowercased()), !Task.isCancelled {
                    image = NSImage(data: data)
                }
            }
    }
}
