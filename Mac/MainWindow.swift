import SwiftUI

struct MainWindow: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.pf) private var t
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 2) {
                navigation("Rules", "list.bullet", app.rules.count)
                navigation("Profiles", "person", app.visible.count)
                Spacer()
                HStack(spacing: 8) {
                    Circle().fill(app.routing ? t.green : t.amber).frame(width: 7, height: 7)
                    Text(app.routing ? "Routing on" : "Routing paused").pfFont(12)
                    Spacer()
                    PFSwitch(on: $app.routing, small: true).accessibilityLabel("Routing")
                }.padding(.horizontal, 8).frame(height: 30)
                navigation("Settings", "gearshape", nil)
            }
            .padding(.horizontal, 10).padding(.top, 16).padding(.bottom, 12)
            .background(t.sidebar.ignoresSafeArea())
            .navigationSplitViewColumnWidth(220)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Group {
                if app.section == "Profiles" { ProfilesView() }
                else { RulesView() }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(t.window).ignoresSafeArea(.container, edges: .top)
        }
        .navigationSplitViewStyle(.balanced)
        .toolbarBackground(.hidden, for: .windowToolbar)
        .foregroundStyle(t.text).pfFont()
        .frame(minWidth: 860, minHeight: 560)
        .transaction { if reduceMotion { $0.animation = nil } }
    }

    private func navigation(_ name: String, _ symbol: String, _ count: Int?) -> some View {
        let active = app.section == name
        return Button {
            if count == nil { app.settings() } else { app.section = name }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: symbol).pfFont(15).frame(width: 16)
                    .foregroundStyle(active ? t.accentText : t.text3)
                Text(name).pfFont(13, active ? .medium : .regular)
                Spacer()
                if let count { Text("\(count)").pfFont(12).foregroundStyle(t.text3) }
            }
            .padding(.horizontal, 8).frame(height: 30).contentShape(Rectangle())
            .background(active ? t.navSelected : Color.clear, in: RoundedRectangle(cornerRadius: 6))
        }.buttonStyle(.plain)
    }
}

struct PFCard<Content: View>: View {
    @Environment(\.pf) private var t
    let title: String
    var hint = ""
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).pfFont(12, .semibold).foregroundStyle(t.text2)
                Spacer()
                Text(hint).pfFont(11.5).foregroundStyle(t.text3)
            }.padding(.horizontal, 4)
            VStack(spacing: 0, content: content)
                .frame(maxWidth: .infinity)
                .background(t.window)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(t.border))
        }
    }
}

private struct WindowHeader<Content: View>: View {
    @Environment(\.pf) private var t
    let title: String
    let caption: String
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Text(title).pfFont(15, .semibold)
                Spacer()
                content()
            }.padding(.horizontal, 20).frame(height: 52)
            Rectangle().fill(t.border).frame(height: 1)
            Text(caption).pfFont(12.5).foregroundStyle(t.text3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: title == "Profiles" ? 720 : .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 6)
        }
    }
}

private struct RulesView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.pf) private var t
    @State private var query = ""
    @State private var editing: Rule?
    @State private var deleted: Rule?
    @State private var selected: UUID?
    @FocusState private var searchFocused: Bool
    @FocusState private var tableFocused: Bool

    private func profile(_ rule: Rule) -> BrowserProfile? {
        app.profiles.first { $0.id == rule.profileID }
    }

    private var results: [Rule] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return app.rules.filter { rule in
            q.isEmpty || rule.pattern.localizedCaseInsensitiveContains(q)
                || profile(rule)?.displayName.localizedCaseInsensitiveContains(q) == true
        }.sorted { $0.date > $1.date }
    }

    private func remove(_ rule: Rule) {
        app.rules.removeAll { $0.id == rule.id }
        selected = nil
        deleted = rule
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WindowHeader(title: "Rules", caption: "Rules are learned when you pick a profile — you rarely need to add one yourself. The most specific match wins.") {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").pfFont(14).foregroundStyle(t.text3)
                    TextField("Search rules or profiles", text: $query)
                        .textFieldStyle(.plain).focused($searchFocused)
                    Button { searchFocused = true } label: { Kbd("⌘F") }
                        .buttonStyle(.plain).keyboardShortcut("f").accessibilityLabel("Find")
                }.padding(.horizontal, 7).frame(width: 240, height: 28)
                    .background(t.field, in: RoundedRectangle(cornerRadius: 7))
                Button {
                    editing = Rule(pattern: "", type: .domain, profileID: app.visible.first?.id ?? app.profiles.first?.id ?? "")
                } label: {
                    Label("Add rule", systemImage: "plus")
                }.buttonStyle(PFButton(primary: true)).keyboardShortcut("n")
            }
            GeometryReader { geo in
                table(geo.size.width)
            }.padding(.horizontal, 12).padding(.bottom, 24)
        }
        .overlay(alignment: .bottom) {
            if let rule = deleted {
                HStack(spacing: 16) {
                    Text("Deleted \(rule.pattern)").lineLimit(1)
                    Button("Undo") {
                        if !app.rules.contains(where: { $0.id == rule.id }) { app.rules.insert(rule, at: 0) }
                        deleted = nil
                    }.buttonStyle(.plain).pfFont(12.5, .semibold).keyboardShortcut("z")
                }
                .pfFont(12.5).foregroundStyle(t.window)
                .padding(.horizontal, 14).frame(height: 36)
                .background(t.text, in: RoundedRectangle(cornerRadius: 9))
                .padding(20)
                .task(id: rule.id) {
                    do { try await Task.sleep(for: .seconds(5)); deleted = nil } catch {}
                }
            }
        }
        .sheet(item: $editing) { draft in
            RuleSheet(rule: draft, remove: { remove(draft) })
                .environmentObject(app)
        }
    }

    private func table(_ width: CGFloat) -> some View {
        let rows = results
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text("Pattern").padding(.leading, 10).frame(width: width * 0.42, alignment: .leading)
                Text("Opens in").padding(.leading, 10).frame(width: width * 0.26, alignment: .leading)
                Text("Match").padding(.leading, 10).frame(width: width * 0.14, alignment: .leading)
                Text("Enabled").padding(.leading, 6).frame(width: width * 0.09, alignment: .leading)
                Spacer(minLength: 0)
            }.pfFont(11.5, .medium).foregroundStyle(t.text3).frame(height: 30)
            Rectangle().fill(t.border).frame(height: 1)
            if rows.isEmpty {
                Text("No rules match “\(query)”. New rules appear here as you open links.")
                    .multilineTextAlignment(.center).foregroundStyle(t.text3).padding(28)
            } else {
                ScrollViewReader { reader in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(rows) { rule in
                                row(rule, width).id(rule.id)
                            }
                        }
                    }
                    .focusable().focused($tableFocused)
                    .onMoveCommand { direction in
                        guard direction == .up || direction == .down else { return }
                        let i = rows.firstIndex { $0.id == selected } ?? (direction == .up ? rows.count : -1)
                        let target = rows[max(0, min(rows.count - 1, i + (direction == .up ? -1 : 1)))]
                        selected = target.id
                        reader.scrollTo(target.id)
                    }
                    .onDeleteCommand {
                        if let rule = rows.first(where: { $0.id == selected }) { remove(rule) }
                    }
                }
            }
        }
    }

    private func row(_ rule: Rule, _ width: CGFloat) -> some View {
        let host = URL(string: rule.pattern.contains("://") ? rule.pattern : "https://" + rule.pattern)?.host ?? ""
        return HStack(spacing: 0) {
            HStack(spacing: 10) {
                FaviconTile(host: host, size: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(rule.pattern).pfFont(13, .medium).help(rule.pattern)
                    Text(rule.learned ? "Learned " + rule.date.formatted(.dateTime.month(.abbreviated).day()) : "Added manually")
                        .pfFont(11.5).foregroundStyle(t.text3)
                }
            }.padding(.horizontal, 10).frame(width: width * 0.42, alignment: .leading)
                .opacity(rule.enabled ? 1 : 0.6)
            HStack(spacing: 6) {
                if let p = profile(rule) {
                    Avatar(profile: p, size: 20)
                    Text(p.displayName).layoutPriority(1)
                    Text(p.browser).pfFont(12).foregroundStyle(t.text3)
                } else { Text("Profile no longer found").foregroundStyle(t.text3) }
            }.padding(.horizontal, 10).frame(width: width * 0.26, alignment: .leading)
                .opacity(rule.enabled ? 1 : 0.6)
            Text(rule.type.label).pfFont(11.5).foregroundStyle(t.text2)
                .padding(.horizontal, 6).frame(height: 20)
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(t.border))
                .padding(.leading, 10).frame(width: width * 0.14, alignment: .leading)
                .opacity(rule.enabled ? 1 : 0.6)
            PFSwitch(on: Binding(get: { rule.enabled }, set: { value in
                if let i = app.rules.firstIndex(where: { $0.id == rule.id }) { app.rules[i].enabled = value }
            })).accessibilityLabel("Enable rule for \(rule.pattern)")
                .padding(.leading, 6).frame(width: width * 0.09, alignment: .leading)
            HStack(spacing: 0) {
                Button { editing = rule } label: { Image(systemName: "pencil").frame(width: 28, height: 28) }
                    .accessibilityLabel("Edit \(rule.pattern)")
                Button { remove(rule) } label: { Image(systemName: "trash").frame(width: 28, height: 28) }
                    .accessibilityLabel("Delete \(rule.pattern)")
            }.buttonStyle(.plain).foregroundStyle(t.text3).pfFont(15)
                .frame(width: width * 0.09).opacity(rule.enabled ? 1 : 0.6)
        }
        .lineLimit(1).frame(height: 48).contentShape(Rectangle())
        .background(selected == rule.id ? t.selection : Color.clear)
        .overlay(alignment: .bottom) { Rectangle().fill(t.border).frame(height: 1) }
        .onTapGesture { selected = rule.id; tableFocused = true }
    }
}

private struct RuleSheet: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.pf) private var t
    @Environment(\.dismiss) private var dismiss
    @State var rule: Rule
    let remove: () -> Void
    private var index: Int? { app.rules.firstIndex { $0.id == rule.id } }
    private var normalized: String? { rule.type.normalized(rule.pattern) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(index == nil ? "New rule" : "Edit rule").pfFont(15, .semibold)
                Text("Links that match open straight in the chosen profile.").pfFont(12.5).foregroundStyle(t.text3)
            }
            VStack(alignment: .leading, spacing: 6) {
                caption("Pattern")
                TextField("e.g. github.com/northwind-io/*", text: $rule.pattern).textFieldStyle(.plain)
                    .font(.system(size: 12.5, design: .monospaced))
                    .padding(.horizontal, 10).frame(height: 30)
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(t.borderStrong))
            }
            VStack(alignment: .leading, spacing: 6) {
                caption("Match")
                PFSegmented(labels: MatchType.allCases.map(\.label), index: Binding(
                    get: { MatchType.allCases.firstIndex(of: rule.type) ?? 0 },
                    set: { rule.type = MatchType.allCases[$0] }
                ))
            }
            VStack(alignment: .leading, spacing: 4) {
                caption("Open in")
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(app.profiles) { p in
                            let active = rule.profileID == p.id
                            Button { rule.profileID = p.id } label: {
                                HStack(spacing: 8) {
                                    Avatar(profile: p, size: 20)
                                    Text(p.displayName)
                                    Text(p.browser).pfFont(12).foregroundStyle(t.text3)
                                    Spacer()
                                    Circle().strokeBorder(active ? t.accent : t.borderStrong, lineWidth: active ? 4 : 1)
                                        .frame(width: 14, height: 14)
                                }.lineLimit(1).padding(.horizontal, 8).frame(height: 34)
                                    .background(active ? t.selection : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
                        }
                    }
                }.frame(height: min(238, CGFloat(app.profiles.count) * 34))
            }
            HStack(spacing: 8) {
                if index != nil {
                    Button("Delete rule") { remove(); dismiss() }.buttonStyle(.plain).foregroundStyle(t.danger)
                }
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(PFButton()).keyboardShortcut(.cancelAction)
                Button("Save rule") {
                    guard let normalized else { return }
                    var saved = rule
                    saved.pattern = normalized
                    if let index { app.rules[index] = saved }
                    else { saved.origin = .manual(Date()); app.rules.insert(saved, at: 0) }
                    dismiss()
                }
                .buttonStyle(PFButton(primary: true)).keyboardShortcut(.defaultAction)
                .disabled(normalized == nil || !app.profiles.contains { $0.id == rule.profileID })
            }
        }.pfFont().foregroundStyle(t.text).padding(20).frame(width: 440).background(t.window)
    }

    private func caption(_ title: String) -> some View {
        Text(title).pfFont(12, .medium).foregroundStyle(t.text2)
    }
}

private struct ProfilesView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.pf) private var t
    @State private var refreshed = false
    @FocusState private var editing: String?

    private var status: String {
        if app.scanning { return "Scanning browsers…" }
        let count = Set(app.profiles.map(\.browserBundleID)).count
        return (refreshed ? "Up to date · " : "") + "\(app.profiles.count) profiles in \(count) browsers"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WindowHeader(title: "Profiles", caption: "Detected automatically from your browsers. Rename a profile to make it easier to spot, or hide the ones you never open links in.") {
                Text(status).pfFont(12).foregroundStyle(t.text3)
                Button { refreshed = true; app.rescan() } label: {
                    Label("Rescan", systemImage: "arrow.clockwise")
                }.buttonStyle(PFButton()).disabled(app.scanning)
            }
            ScrollView {
                VStack(spacing: 22) {
                    group(app.visible, visible: true)
                    group(app.profiles.filter { !$0.isVisible }, visible: false)
                }
                .frame(maxWidth: 760).frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 28)
            }
        }
    }

    private func group(_ profiles: [BrowserProfile], visible: Bool) -> some View {
        PFCard(title: visible ? "In the picker" : "Hidden",
               hint: visible ? "Order sets the 1–9 shortcuts" : "Never shown, but rules can still use them") {
            if profiles.isEmpty {
                Text(visible ? "No visible profiles." : "No hidden profiles.").foregroundStyle(t.text3).padding(16)
            }
            ForEach(Array(profiles.enumerated()), id: \.element.id) { index, p in
                if index > 0 { Rectangle().fill(t.border).frame(height: 1) }
                if visible {
                    row(p, index: index)
                        .draggable(p.id)
                        .dropDestination(for: String.self) { ids, _ in
                            guard let id = ids.first else { return false }
                            return move(id, to: index)
                        }
                        .accessibilityAction(named: "Move up") { _ = move(p.id, to: index - 1) }
                        .accessibilityAction(named: "Move down") { _ = move(p.id, to: index + 1) }
                } else { row(p, index: index) }
            }
        }
    }

    private func move(_ id: String, to index: Int) -> Bool {
        var items = app.visible
        guard items.indices.contains(index), let from = items.firstIndex(where: { $0.id == id }) else { return false }
        let moved = items.remove(at: from)
        items.insert(moved, at: index)
        items += app.profiles.filter { !$0.isVisible }
        for i in items.indices { items[i].order = i }
        withAnimation(.easeOut(duration: 0.18)) { app.profiles = items }
        return true
    }

    private func row(_ p: BrowserProfile, index: Int) -> some View {
        HStack(spacing: 12) {
            HStack(spacing: 12) {
                Avatar(profile: p, size: 32, badge: true)
                VStack(alignment: .leading, spacing: 2) {
                    TextField(p.detectedName, text: Binding(get: { p.displayName }, set: { name in
                        if let i = app.profiles.firstIndex(where: { $0.id == p.id }) { app.profiles[i].displayName = name }
                    })).textFieldStyle(.plain).pfFont(13, .medium)
                        .focused($editing, equals: p.id)
                        .accessibilityLabel("Display name for \(p.browser) \(p.profileKey)")
                        .padding(.horizontal, 4).frame(height: 21)
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(editing == p.id ? t.accent : Color.clear))
                        .onSubmit { editing = nil }
                        .onChange(of: editing) { old, new in
                            if old == p.id, new != p.id, let i = app.profiles.firstIndex(where: { $0.id == p.id }),
                               app.profiles[i].displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                app.profiles[i].displayName = p.detectedName
                            }
                        }
                    Text([p.browser, p.profileKey, p.account].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                        .pfFont(11.5).foregroundStyle(t.text3).lineLimit(1).padding(.leading, 4)
                }
                Spacer()
                Kbd(p.isVisible && index < 9 ? "\(index + 1)" : "–")
                Text("Show in picker").pfFont(12).foregroundStyle(t.text3)
            }.opacity(p.isVisible ? 1 : 0.62)
            PFSwitch(on: Binding(get: { p.isVisible }, set: { visible in
                if let i = app.profiles.firstIndex(where: { $0.id == p.id }) {
                    withAnimation(.easeOut(duration: 0.18)) { app.profiles[i].isVisible = visible }
                }
            })).accessibilityLabel("Show \(p.displayName) in picker")
        }.padding(.horizontal, 14).frame(height: 58).contentShape(Rectangle())
    }
}
