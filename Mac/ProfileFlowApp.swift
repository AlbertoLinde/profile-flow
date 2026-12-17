import SwiftUI
import AppKit
import ServiceManagement
import UniformTypeIdentifiers

@main
@MainActor
struct ProfileFlowApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var app = AppState.shared

    var body: some Scene {
        MenuBarExtra(isInserted: $app.menubar) {
            Themed { MenuBarView() }.environmentObject(app)
        } label: {
            Image("MenuBarIcon").renderingMode(.template)
                .opacity(app.routing ? 1 : 0.45)
                .scaleEffect(app.pulse ? 1.18 : 1)
                .animation(.easeInOut(duration: 0.24), value: app.pulse)
                .accessibilityLabel("ProfileFlow")
        }.menuBarExtraStyle(.window)
        Settings {
            Themed { SettingsView() }.environmentObject(app)
        }.windowResizability(.contentSize)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let app = AppState.shared
    func applicationDidFinishLaunching(_ notification: Notification) { app.start() }
    func applicationDidBecomeActive(_ notification: Notification) { app.checkDefault() }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { app.main("Rules") }
        return true
    }
    func application(_ application: NSApplication, open urls: [URL]) {
        let option = NSEvent.modifierFlags.contains(.option)
        let source = NSWorkspace.shared.frontmostApplication?.localizedName ?? "macOS"
        for url in urls { app.receive(url, source: source, option: option) }
    }
}

struct LinkRequest {
    let url: URL
    let source: String
    let option: Bool
    var force = false
}

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()
    let store = RuleStore()
    let defaults = UserDefaults.standard
    private var watcher: BrowserWatcher?
    private var started = false
    private var restoringLogin = false
    private var canWriteRules = false
    private var ready = false
    private var pending = [LinkRequest]()
    private var panel: PickerPanel?
    private var windows: [String: NSWindow] = [:]
    private var timer: Timer?
    private var hotkeys: HotKeys?
    private var messagePanel: NSPanel?
    @Published var pulse = false
    @Published var rules: [Rule] = [] {
        didSet { if canWriteRules { attempt { try store.saveRules(rules) } } }
    }
    @Published var profiles: [BrowserProfile] = [] {
        didSet { attempt { try store.saveProfiles(profiles) } }
    }
    var visible: [BrowserProfile] { profiles.filter(\.isVisible) }
    @Published var section = "Rules"
    @Published var scanning = false
    @Published var isDefault = false
    @Published var exportMessage = ""
    @Published var shortcuts = [String]()
    @Published var last: (url: URL, profile: BrowserProfile, date: Date)?
    @Published var unknown = 0 { didSet { defaults.set(unknown, forKey: "unknown") } }
    @Published var fallback = "" { didSet { defaults.set(fallback, forKey: "fallback") } }
    @Published var scope = 0 { didSet { defaults.set(scope, forKey: "scope") } }
    @Published var alt = true { didSet { defaults.set(alt, forKey: "alt") } }
    @Published var menubar = true { didSet { defaults.set(menubar, forKey: "menubar") } }
    @Published var appearance = 0 {
        didSet { defaults.set(appearance, forKey: "appearance"); applyAppearance() }
    }
    @Published var login = false {
        didSet {
            guard started, !restoringLogin, oldValue != login else { return }
            do {
                if login { try SMAppService.mainApp.register() }
                else { try SMAppService.mainApp.unregister() }
            } catch {
                restoringLogin = true
                login = oldValue
                restoringLogin = false
                notify(error.localizedDescription)
            }
        }
    }
    @Published var pauseKind = 0
    @Published var until: Date?
    var routing: Bool {
        get { (until ?? .distantPast) <= Date() }
        set { pause(newValue ? 0 : 1) }
    }
    var lastID: String { defaults.string(forKey: "lastID") ?? "" }
    var router: URLRouter {
        URLRouter(rules: rules, profiles: profiles, paused: !routing, fallbackID: fallback,
                  lastID: lastID, unknown: unknown, optionEnabled: alt)
    }

    private init() {
        let d = UserDefaults.standard
        d.register(defaults: ["alt": true, "menubar": true])
        unknown = d.integer(forKey: "unknown")
        fallback = d.string(forKey: "fallback") ?? ""
        scope = d.integer(forKey: "scope")
        alt = d.bool(forKey: "alt")
        menubar = d.bool(forKey: "menubar")
        appearance = d.integer(forKey: "appearance")
        until = d.object(forKey: "until") as? Date
        pauseKind = d.integer(forKey: "pauseKind")
        login = SMAppService.mainApp.status == .enabled
    }

    func start() {
        applyAppearance()
        checkDefault()
        attempt {
            rules = try store.loadRules()
            canWriteRules = true
        }
        scheduleResume()
        started = true
        hotkeys = HotKeys { [weak self] index in self?.shortcut(index) }
        shortcuts = hotkeys?.labels ?? []
        watcher = BrowserWatcher { [weak self] in
            DispatchQueue.main.async { self?.rescan() }
        }
        rescan()
        if !defaults.bool(forKey: "onboarded") && pending.isEmpty {
            showWelcome()
        }
    }

    func showWelcome() {
        show("Welcome", size: CGSize(width: 760, height: 600)) { OnboardingView() }
    }

    func resetPickerShortcut() throws {
        try hotkeys?.resetPicker()
        shortcuts = hotkeys?.labels ?? []
    }

    func rescan() {
        guard !scanning else { return }
        scanning = true
        Task {
            let detected = await Task.detached(priority: .userInitiated) {
                // Load the bundled suffix index before the first interactive decision.
                _ = URLRouter.domain(for: URL(string: "https://sub.example.com")!)
                return ProfileDetector.scan()
            }.value
            do { profiles = try store.merge(detected) }
            catch { notify(error.localizedDescription) }
            if fallback.isEmpty { fallback = visible.first?.id ?? profiles.first?.id ?? "" }
            scanning = false
            ready = true
            processNext()
        }
    }

    func receive(_ url: URL, source: String, option: Bool, force: Bool = false) {
        guard ["http","https"].contains(url.scheme?.lowercased() ?? ""), url.host != nil else {
            if url.isFileURL, ["html","htm","xhtml"].contains(url.pathExtension.lowercased()) {
                pending.append(LinkRequest(url: url, source: source, option: false, force: true))
                processNext()
            }
            return
        }
        pending.append(LinkRequest(url: url, source: source, option: option, force: force))
        processNext()
    }

    func processNext() {
        guard ready, panel == nil, !pending.isEmpty else { return }
        let request = pending.removeFirst()
        let result: URLRouter.Decision = request.force ? .picker(nil) :
            router.route(request.url, sourceApp: request.source, modifiers: request.option)
        switch result {
        case .open(let profile):
            launch(request.url, profile)
            DispatchQueue.main.async { self.processNext() }
        case .picker(let note):
            let picker = PickerPanel(request: request, note: note, app: self)
            panel = picker
            picker.present()
        }
    }

    func closed(_ picker: PickerPanel) {
        guard panel === picker else { return }
        panel = nil
        DispatchQueue.main.async { self.processNext() }
    }

    func launch(_ url: URL?, _ p: BrowserProfile, completion: ((Bool) -> Void)? = nil) {
        Launcher.open(url, in: p) { [weak self] error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let error {
                    completion?(false)
                    let alert = NSAlert(error: error)
                    if let other = self.profiles.first(where: { $0.id == self.fallback && $0.id != p.id }) ??
                        self.profiles.first(where: { $0.id != p.id }) {
                        alert.addButton(withTitle: "Open in \(other.displayName)")
                        alert.addButton(withTitle: "Cancel")
                        if alert.runModal() == .alertFirstButtonReturn {
                            Launcher.open(url, in: other) { failure in
                                if let failure { DispatchQueue.main.async { self.notify(failure.localizedDescription) } }
                            }
                        }
                    } else { alert.runModal() }
                    return
                }
                if let url {
                    self.last = (url, p, Date())
                    self.defaults.set(p.id, forKey: "lastID")
                }
                completion?(true)
            }
        }
    }

    func reopen(_ url: URL, in profile: BrowserProfile) {
        launch(url, profile) { success in
            guard success, let rule = RuleMatcher.best(url, rules: self.rules),
                  rule.profileID != profile.id else { return }
            let alert = NSAlert()
            alert.messageText = "Open \(rule.pattern) in \(profile.displayName) next time?"
            alert.addButton(withTitle: "Update rule")
            alert.addButton(withTitle: "Keep current rule")
            if alert.runModal() == .alertFirstButtonReturn,
               let i = self.rules.firstIndex(where: { $0.id == rule.id }) {
                self.rules[i].profileID = profile.id
            }
        }
    }

    func pause(_ kind: Int) {
        pauseKind = kind
        switch kind {
        case 1: until = Date().addingTimeInterval(3600)
        case 2: until = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0,
                                              of: Calendar.current.date(byAdding: .day, value: 1, to: Date())!)
        case 3: until = .distantFuture
        default: until = nil
        }
        defaults.set(until, forKey: "until")
        defaults.set(kind, forKey: "pauseKind")
        scheduleResume()
    }

    private func scheduleResume() {
        timer?.invalidate()
        guard let until, until != .distantFuture else { return }
        guard until > Date() else { pause(0); return }
        timer = Timer.scheduledTimer(withTimeInterval: until.timeIntervalSinceNow, repeats: false) { _ in
            DispatchQueue.main.async { self.pause(0) }
        }
    }

    private func applyAppearance() {
        NSApp.appearance = appearance == 0 ? nil : NSAppearance(named: appearance == 1 ? .aqua : .darkAqua)
    }

    func checkDefault() {
        isDefault = ["http", "https"].allSatisfy {
            NSWorkspace.shared.urlForApplication(toOpen: URL(string: "\($0)://example.com")!)?.standardizedFileURL ==
                Bundle.main.bundleURL.standardizedFileURL
        }
    }

    func makeDefault() {
        Task {
            do {
                for scheme in ["https","http"] {
                    checkDefault()
                    if isDefault { break }
                    try await NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpenURLsWithScheme: scheme)
                }
            } catch { notify(error.localizedDescription) }
            checkDefault()
        }
    }
    func openSystem() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension")!)
    }

    func importRules() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        attempt { rules = try store.importRules(from: url, existing: rules) }
    }

    func exportRules() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "ProfileFlow Rules.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        attempt {
            try store.exportRules(rules, profiles: profiles, to: url)
            exportMessage = "Saved \(url.lastPathComponent) to \(url.deletingLastPathComponent().lastPathComponent)"
        }
    }
    private func attempt(_ body: () throws -> Void) {
        do { try body() } catch { notify(error.localizedDescription) }
    }

    func main(_ page: String) {
        section = page
        show("ProfileFlow", size: CGSize(width: 1120, height: 810)) { MainWindow() }
    }

    func settings() {
        checkDefault()
        show("Settings", size: nil) { SettingsView() }
    }

    // Hosting controllers permit opening windows from an incoming URL even when
    // the menu extra has never been displayed or the user has hidden it.
    private func show<V: View>(_ key: String, size: CGSize?, @ViewBuilder content: @escaping () -> V) {
        if windows[key] == nil {
            let host = NSHostingController(rootView: Themed(content: content).environmentObject(self))
            let window = NSWindow(contentViewController: host)
            window.styleMask = [.titled, .closable, .fullSizeContentView]
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.title = key
            window.isReleasedWhenClosed = false
            if key == "ProfileFlow" {
                window.styleMask.formUnion([.resizable, .miniaturizable])
                window.contentMinSize = CGSize(width: 860, height: 560)
                host.sizingOptions = [.minSize]
            } else {
                host.sizingOptions = [.preferredContentSize, .minSize, .maxSize]
                window.standardWindowButton(.zoomButton)?.isEnabled = false
                window.standardWindowButton(.miniaturizeButton)?.isEnabled = false
            }
            if let size { window.setContentSize(size) }
            window.center()
            windows[key] = window
        }
        NSApp.activate(ignoringOtherApps: true)
        windows[key]?.makeKeyAndOrderFront(nil)
    }

    func markComplete() {
        defaults.set(true, forKey: "onboarded")
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            pulse = true
            DispatchQueue.main.asyncAfter(deadline: .now()+0.25) { self.pulse = false }
        }
    }
    func finish() {
        windows.removeValue(forKey: "Welcome")?.close()
        if !menubar { main("Rules") }
    }

    func record(_ index: Int, event: NSEvent) throws {
        try hotkeys?.record(index, event: event)
        shortcuts = hotkeys?.labels ?? []
    }
    func shortcut(_ index: Int) {
        switch index {
        case 0:
            guard let raw = NSPasteboard.general.string(forType: .string),
                  let url = URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines)),
                  ["http","https"].contains(url.scheme?.lowercased() ?? ""), url.host != nil else {
                notify("Copy a web link first."); return
            }
            receive(url, source: "Clipboard", option: false, force: true)
        case 1:
            routing.toggle()
            notify(routing ? "Routing on" : "Routing paused")
        default: main("Rules")
        }
    }

    func notify(_ message: String) {
        messagePanel?.orderOut(nil)
        let hud = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let host = NSHostingView(rootView: Text(message).pfFont(12.5).padding(12)
            .foregroundStyle(Color(nsColor: .windowBackgroundColor))
            .background(Color.primary, in: RoundedRectangle(cornerRadius: 9)).frame(maxWidth: 480))
        hud.contentView = host
        hud.isOpaque = false
        hud.backgroundColor = .clear
        hud.level = .floating
        hud.setContentSize(host.fittingSize)
        hud.center()
        hud.orderFrontRegardless()
        messagePanel = hud
        DispatchQueue.main.asyncAfter(deadline: .now()+3) { hud.orderOut(nil) }
    }
}


