import SwiftUI
import AppKit

@MainActor
final class PickerModel: ObservableObject {
    let request: LinkRequest
    let note: String?
    let suggested: String?
    let app: AppState
    weak var panel: PickerPanel?
    @Published var index: Int
    @Published var scope: Int
    @Published var remember: Bool
    @Published var opened: BrowserProfile?
    @Published var busy = false
    @Published var saved: Rule?
    private var hover = false
    private var timer: DispatchWorkItem?
    private let scopeKey: String
    var type: MatchType { MatchType.allCases[scope] }
    var url: URL { request.url }
    var host: String { url.host ?? url.lastPathComponent }
    var pattern: String { type.pattern(for: url) }

    init(_ request: LinkRequest, note: String?, app: AppState) {
        self.request = request
        self.note = note
        self.app = app
        let preferred = app.router.suggestion(for: request.url)?.id
        suggested = preferred
        index = app.visible.firstIndex { $0.id == (preferred ?? app.lastID) } ?? 0
        remember = !request.url.isFileURL
        let key = "scope." + URLRouter.domain(for: request.url)
        scopeKey = key
        let smart = app.defaults.string(forKey: key).flatMap(MatchType.init(rawValue:)) ??
            URLRouter.smartScope(for: request.url)
        scope = (1...4).contains(app.scope) ? app.scope - 1 : (MatchType.allCases.firstIndex(of: smart) ?? 0)
    }

    var description: String {
        switch type {
        case .domain: return "All of " + pattern
        case .subdomain: return "This workspace only"
        case .path: return "Pages under /" + String(url.path.split(separator: "/").first ?? "")
        case .exact: return "This link only"
        }
    }

    func chooseScope(_ value: Int) {
        scope = value
        app.defaults.set(type.rawValue, forKey: scopeKey)
    }

    func open(_ i: Int, once: Bool = false) {
        guard !busy, opened == nil, app.visible.indices.contains(i) else { return }
        busy = true
        index = i
        let profile = app.visible[i]
        let rule = remember && !once && !url.isFileURL
            ? Rule(pattern: pattern, type: type, profileID: profile.id, origin: .learned(Date()))
            : nil
        app.launch(url, profile) { [self] success in
            busy = false
            guard success else { panel?.dismiss(); return }
            if let rule {
                app.rules.insert(rule, at: 0)
                saved = rule
            }
            opened = profile
            panel?.resize()
            scheduleClose()
        }
    }

    func undo() {
        guard let id = saved?.id else { return }
        timer?.cancel()
        app.rules.removeAll { $0.id == id }
        saved = nil
        opened = nil
        panel?.resize()
        panel?.makeKeyAndOrderFront(nil)
    }

    func pointer(_ inside: Bool) {
        hover = inside
        scheduleClose()
    }

    func scheduleClose() {
        timer?.cancel()
        guard opened != nil, !hover else { return }
        let item = DispatchWorkItem { [weak self] in self?.panel?.dismiss() }
        timer = item
        DispatchQueue.main.asyncAfter(deadline: .now()+1.2, execute: item)
    }

    func handle(_ event: NSEvent) -> Bool {
        guard !busy else { return true }
        if event.keyCode == 53 { panel?.dismiss(); return true }
        if opened != nil { return false }
        let count = app.visible.count
        if let n = Int(event.charactersIgnoringModifiers ?? ""), (1...9).contains(n), n <= count {
            open(n - 1)
            return true
        }
        switch event.keyCode {
        case 125, 126:
            if count > 0 { index = (index + (event.keyCode == 125 ? 1 : count-1)) % count }
        case 36, 76: open(index, once: event.modifierFlags.contains(.command))
        case 48: if !url.isFileURL { chooseScope((scope + (event.modifierFlags.contains(.shift) ? 3 : 1)) % 4) }
        case 49: if !url.isFileURL { remember.toggle() }
        default: return false
        }
        return true
    }
}

final class PickerPanel: NSPanel {
    let model: PickerModel
    let host: NSHostingView<AnyView>
    private var closing = false
    private var local: Any?
    private var outside: Any?
    private var screenFrame = NSScreen.main?.visibleFrame ?? .zero
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(request: LinkRequest, note: String?, app: AppState) {
        let state = PickerModel(request, note: note, app: app)
        model = state
        host = NSHostingView(rootView: AnyView(Themed { PickerView(model: state, app: app) }))
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        state.panel = self
        isOpaque = false
        backgroundColor = .clear
        isReleasedWhenClosed = false
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        hasShadow = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        host.sizingOptions = [.intrinsicContentSize]
        contentView = host
    }
    func present() {
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) {
            screenFrame = screen.visibleFrame
        }
        resize()
        alphaValue = 0
        makeKeyAndOrderFront(nil)
        local = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self, self.model.handle(event) else { return event }
            return nil
        }
        outside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown,.rightMouseDown]) { [weak self] _ in
            if self?.model.busy == false { self?.dismiss() }
        }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            animator().alphaValue = 1
        }
    }
    func resize() {
        DispatchQueue.main.async { [weak self] in self?.fit() }
        fit()
    }
    private func fit() {
        let h = min(host.fittingSize.height, screenFrame.height)
        let center = frame.width > 0 ? CGPoint(x: frame.midX, y: frame.midY) :
                                      CGPoint(x: screenFrame.midX, y: screenFrame.midY)
        setFrame(NSRect(x: center.x-200, y: max(screenFrame.minY, min(screenFrame.maxY-h, center.y-h/2)),
                        width: 400, height: h), display: true)
        invalidateShadow()
    }
    override func resignKey() {
        super.resignKey()
        if !model.busy && model.opened == nil { dismiss() }
    }
    func dismiss() {
        guard !closing else { return }
        closing = true
        if let local { NSEvent.removeMonitor(local) }
        if let outside { NSEvent.removeMonitor(outside) }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            animator().alphaValue = 0
        } completionHandler: {
            DispatchQueue.main.async {
                self.orderOut(nil)
                self.model.app.closed(self)
            }
        }
    }
}

private struct PickerView: View {
    @ObservedObject var model: PickerModel
    @ObservedObject var app: AppState
    @Environment(\.pf) private var t
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 0) {
            if let profile = model.opened { done(profile) }
            else {
                header
                list
                if !model.url.isFileURL { rememberBlock }
                footer
            }
        }.frame(width: 400).fixedSize(horizontal: false, vertical: true)
        .background(t.window).clipShape(RoundedRectangle(cornerRadius: 12))
        .scaleEffect(appeared || reduced ? 1 : 0.98)
        .onAppear { withAnimation(.easeOut(duration: 0.16)) { appeared = true } }
        .onHover { model.pointer($0) }
        .onChange(of: app.visible) { _, value in
            model.index = max(0, min(model.index, value.count-1))
            model.panel?.resize()
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            FaviconTile(host: model.host, size: 32)
            VStack(alignment: .leading, spacing: 0) {
                (Text(model.host).fontWeight(.semibold) +
                 Text(model.url.isFileURL ? "" : model.url.path).foregroundColor(t.text3))
                    .frame(height: 18)
                Text("From \(model.request.source) · \(model.note ?? "No rule for this site yet")")
                    .pfFont(11.5).foregroundStyle(t.text3).frame(height: 16)
            }.lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 12)
    }

    @ViewBuilder private var list: some View {
        if app.visible.isEmpty {
            Button("Profiles…") { model.panel?.dismiss(); app.main("Profiles") }
                .buttonStyle(PFButton()).padding(16)
        } else {
            ScrollViewReader { reader in
                ScrollView {
                    VStack(spacing: 1) {
                        ForEach(Array(app.visible.enumerated()), id: \.element.id) { i, p in
                            row(p, i).id(i)
                        }
                    }
                }.frame(height: CGFloat(min(app.visible.count, 8) * 47 - 1))
                .onChange(of: model.index, initial: true) { _, value in reader.scrollTo(value) }
            }.padding(.horizontal, 6).padding(.bottom, 6)
        }
    }

    private func row(_ p: BrowserProfile, _ i: Int) -> some View {
        let account = [p.browser, p.account].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        return HStack(spacing: 12) {
            Avatar(profile: p, size: 28, badge: true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(p.displayName).pfFont(13, .medium)
                    if p.id == model.suggested {
                        Text("Suggested").pfFont(10.5, .medium).foregroundStyle(t.accentText)
                    }
                }
                Text(account).pfFont(11.5).foregroundStyle(t.text3)
            }.lineLimit(1)
            Spacer()
            if i < 9 { Kbd("\(i+1)", size: 20) }
        }.padding(.horizontal, 10).frame(height: 46)
        .background(model.index == i ? t.selection : Color.clear, in: RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .onHover { if $0 { model.index = i } }
        .onTapGesture(count: 2) { model.open(i) }
        .onTapGesture { model.index = i }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(p.displayName), \(account)" + (i < 9 ? ", shortcut \(i+1)" : ""))
        .accessibilityAddTraits(model.index == i ? [.isButton,.isSelected] : .isButton)
        .accessibilityAction { model.open(i) }
    }

    private var rememberBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            PFCheckbox(on: $model.remember, label: "Remember my choice for")
            PFSegmented(labels: MatchType.allCases.map(\.label),
                        index: Binding(get: { model.scope }, set: model.chooseScope))
                .opacity(model.remember ? 1 : 0.4)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(model.pattern).font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(t.accentText).lineLimit(1).truncationMode(.tail)
                Text(model.description).pfFont(11.5).foregroundStyle(t.text3).lineLimit(1)
                    .layoutPriority(1)
            }.opacity(model.remember ? 1 : 0.4)
        }.padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 14)
        .overlay(alignment: .top) { t.border.frame(height: 1) }
    }

    private func hint(_ key: String, _ text: String) -> some View {
        HStack(spacing: 5) { Kbd(key); Text(text).pfFont(11.5).foregroundStyle(t.text3) }.fixedSize()
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if !app.visible.isEmpty { hint("1–\(min(9, app.visible.count))", "Pick") }
            hint("⌘↩", "Open once")
            hint("esc", "Cancel")
            Spacer(minLength: 0)
            Button { model.open(model.index) } label: {
                HStack(spacing: 8) { Text("Open"); Text("↩").pfFont(11).opacity(0.8) }
            }.buttonStyle(PFButton(primary: true)).disabled(app.visible.isEmpty || model.busy)
        }.padding(.leading, 16).padding(.trailing, 12).padding(.vertical, 10)
        .background(t.sidebar).overlay(alignment: .top) { t.border.frame(height: 1) }
    }

    private func done(_ p: BrowserProfile) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Avatar(profile: p, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Opened in \(p.displayName)").fontWeight(.semibold)
                    Text("\(p.browser) · \(model.host)").pfFont(11.5).foregroundStyle(t.text3)
                }.lineLimit(1)
                Spacer()
                Image(systemName: "checkmark.circle.fill").pfFont(20).foregroundStyle(t.green)
            }
            if let rule = model.saved {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Rule saved · \(rule.type.label)").pfFont(12, .medium)
                        Text(rule.pattern).font(.system(size: 11.5, design: .monospaced)).lineLimit(1)
                            .foregroundStyle(t.accentText)
                    }
                    Spacer()
                    Button("Undo", action: model.undo).buttonStyle(.plain).foregroundStyle(t.accentText)
                }.padding(.horizontal, 12).padding(.vertical, 10).pfOutline(t.sidebar, t.border, 9)
            } else {
                Text("Opened once. Nothing was remembered.").pfFont(11.5).foregroundStyle(t.text3)
            }
        }.padding(16)
    }
}

