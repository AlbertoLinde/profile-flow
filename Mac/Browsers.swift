import AppKit
import Darwin

enum ProfileDetector {
    private static let support = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support", isDirectory: true)
    private static let chromium = [
        ("com.google.Chrome", "Chrome", "Google/Chrome"),
        ("com.microsoft.edgemac", "Edge", "Microsoft Edge"),
        ("com.brave.Browser", "Brave", "BraveSoftware/Brave-Browser"),
        ("com.vivaldi.Vivaldi", "Vivaldi", "Vivaldi"),
        ("org.chromium.Chromium", "Chromium", "Chromium")
    ]

    static var files: [URL] {
        chromium.map { support.appendingPathComponent($0.2 + "/Local State") }
            + [support.appendingPathComponent("Firefox/profiles.ini")]
    }

    static func scan() -> [BrowserProfile] {
        let workspace = NSWorkspace.shared
        let handlers = workspace.urlsForApplications(toOpen: URL(string: "https://example.com")!)
        func app(_ id: String) -> URL? {
            guard id != Bundle.main.bundleIdentifier else { return nil }
            return handlers.first { Bundle(url: $0)?.bundleIdentifier == id }
                ?? workspace.urlForApplication(withBundleIdentifier: id)
        }
        let colors = ["#2F63D0", "#C2410C", "#15803D", "#7C3AED", "#52525B", "#71717A", "#0F766E"]
        var result: [BrowserProfile] = []
        func add(_ id: String, _ appURL: URL, _ browser: String, _ key: String, _ name: String,
                 _ account: String? = nil, _ picture: URL? = nil) {
            guard !key.isEmpty, !result.contains(where: { $0.id == id + "|" + key }) else { return }
            let hidden = ["test", "testing", "guest", "guest profile", "qa"].contains(name.lowercased())
            let color = browser == "Safari" ? colors[4] : colors[result.count % colors.count]
            result.append(BrowserProfile(browserBundleID: id, profileKey: key, detectedName: name,
                                         account: account, displayName: name, colorHex: color,
                                         isVisible: !hidden, order: result.count, browser: browser,
                                         avatarURL: picture, appURL: appURL))
        }
        for (id, browser, directory) in chromium {
            let folder = support.appendingPathComponent(directory, isDirectory: true)
            guard let application = app(id),
                  let data = try? Data(contentsOf: folder.appendingPathComponent("Local State")),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let profile = json["profile"] as? [String: Any],
                  let cache = profile["info_cache"] as? [String: [String: Any]] else { continue }
            for key in cache.keys.sorted(by: { $0.localizedStandardCompare($1) == .orderedAscending }) {
                guard !key.contains("/"), key != ".", key != "..", let info = cache[key] else { continue }
                let name = [info["name"], info["gaia_name"]].compactMap { $0 as? String }.first { !$0.isEmpty } ?? key
                let email = info["user_name"] as? String
                let photo = folder.appendingPathComponent(key).appendingPathComponent("Google Profile Picture.png")
                add(id, application, browser, key, name, email == "" ? nil : email,
                    FileManager.default.fileExists(atPath: photo.path) ? photo : nil)
            }
        }
        let firefox = "org.mozilla.firefox"
        if let application = app(firefox) {
            let base = support.appendingPathComponent("Firefox")
            if let ini = try? String(contentsOf: base.appendingPathComponent("profiles.ini"), encoding: .utf8) {
                for section in ini.components(separatedBy: "[Profile").dropFirst() {
                    guard let end = section.firstIndex(of: "]"), Int(section[..<end]) != nil else { continue }
                    var fields = [String: String]()
                    for line in section.split(whereSeparator: { $0.isNewline }).dropFirst() {
                        if line.hasPrefix("[") { break }
                        let kv = line.split(separator: "=", maxSplits: 1)
                        if kv.count == 2 { fields[String(kv[0])] = String(kv[1]) }
                    }
                    guard let name = fields["Name"], let path = fields["Path"] else { continue }
                    let directory = fields["IsRelative"] == "0" ? URL(fileURLWithPath: path) : base.appendingPathComponent(path)
                    guard FileManager.default.fileExists(atPath: directory.path) else { continue }
                    add(firefox, application, "Firefox", name, name)
                }
            }
        }
        if let safari = app("com.apple.Safari") {
            add("com.apple.Safari", safari, "Safari", "default", "Safari")
        }
        return result
    }
}

// Chromium replaces Local State atomically, so watch the parent when the file is absent.
// Coalesce bursts and re-arm after a rename. Notifications are delivered on the main queue.
final class BrowserWatcher {
    private var sources: [DispatchSourceFileSystemObject] = []
    private var token: NSObjectProtocol?
    private var pending: DispatchWorkItem?
    private let onChange: () -> Void

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
        watch()
        token = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  ["com.google.Chrome", "com.microsoft.edgemac", "com.brave.Browser", "com.vivaldi.Vivaldi",
                   "org.chromium.Chromium", "org.mozilla.firefox", "com.apple.Safari"].contains(app.bundleIdentifier ?? "") else { return }
            self?.schedule()
        }
    }

    private func schedule() {
        pending?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.watch()
            self?.onChange()
        }
        pending = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: item)
    }

    private func watch() {
        sources.forEach { $0.cancel() }
        sources.removeAll()
        for file in ProfileDetector.files {
            let target = FileManager.default.fileExists(atPath: file.path) ? file : file.deletingLastPathComponent()
            let fd = Darwin.open(target.path, O_EVTONLY)
            guard fd >= 0 else { continue }
            let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd,
                eventMask: [.write, .rename, .delete, .revoke], queue: .main)
            source.setEventHandler { [weak self] in self?.schedule() }
            source.setCancelHandler { Darwin.close(fd) }
            sources.append(source)
            source.resume()
        }
    }

    deinit {
        pending?.cancel()
        sources.forEach { $0.cancel() }
        if let token { NSWorkspace.shared.notificationCenter.removeObserver(token) }
    }
}

enum Launcher {
    static func open(_ url: URL?, in profile: BrowserProfile, completion: @escaping (Error?) -> Void) {
        guard let app = profile.appURL,
              let bundle = Bundle(url: app), bundle.bundleIdentifier == profile.browserBundleID,
              profile.browserBundleID != Bundle.main.bundleIdentifier else {
            completion(CocoaError(.fileNoSuchFile)); return
        }
        if let url, !url.isFileURL && !["https", "http"].contains(url.scheme?.lowercased() ?? "") {
            completion(URLError(.unsupportedURL)); return
        }
        if profile.browserBundleID == "com.apple.Safari" {
            let config = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.open([url ?? URL(string: "about:blank")!], withApplicationAt: app,
                                    configuration: config) { _, error in
                DispatchQueue.main.async { completion(error) }
            }
            return
        }
        guard let executable = bundle.executableURL else { completion(CocoaError(.fileNoSuchFile)); return }
        let firefox = profile.browserBundleID == "org.mozilla.firefox"
        var args = firefox ? ["-P", profile.profileKey] : ["--profile-directory=" + profile.profileKey]
        if url == nil { args.append(firefox ? "-new-window" : "--new-window") }
        args.append(url?.absoluteString ?? "about:blank")
        let process = Process()
        process.executableURL = executable
        process.arguments = args
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                if !process.isRunning && process.terminationStatus != 0 {
                    completion(NSError(domain: "ProfileFlow.Launcher", code: Int(process.terminationStatus),
                                       userInfo: [NSLocalizedDescriptionKey: "Couldn’t open \(profile.browser)."]))
                    return
                }
                let apps = NSRunningApplication.runningApplications(withBundleIdentifier: profile.browserBundleID)
                _ = (apps.first { $0.processIdentifier == process.processIdentifier } ?? apps.first)?.activate()
                completion(nil)
            }
        } catch { completion(error) }
    }
}

