import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.pf) private var t
    @State private var reopen = false
    private let choices = ["1 hour", "Until tomorrow", "Until I resume"]

    private var status: String {
        if app.routing { return "Routing on · \(app.rules.count) rules" }
        switch app.pauseKind {
        case 2: return "Paused until tomorrow, 09:00"
        case 3: return "Paused until you resume"
        default: return "Paused until " + (app.until ?? Date()).formatted(date: .omitted, time: .shortened)
        }
    }
    private var separator: some View {
        t.border.frame(height: 1).padding(.horizontal, 7).padding(.vertical, 4)
    }
    private func title(_ text: String) -> some View {
        Text(text).pfFont(11, .semibold).foregroundStyle(t.text3)
            .padding(.horizontal, 7).padding(.top, 5).padding(.bottom, 4)
    }
    private var header: some View {
        HStack(spacing: 10) {
            Image("MenuBarIcon").renderingMode(.template).foregroundStyle(t.white)
                .frame(width: 28, height: 28)
                .background(t.isDark ? t.navSelected : t.tile, in: RoundedRectangle(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 1) {
                Text("ProfileFlow").fontWeight(.semibold)
                HStack(spacing: 6) {
                    Circle().fill(app.routing ? t.green : t.amber).frame(width: 6, height: 6)
                    Text(status).pfFont(11.5).foregroundStyle(t.text3).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            PFSwitch(on: $app.routing).accessibilityLabel("Automatic routing")
        }.padding(.horizontal, 7).padding(.top, 6).padding(.bottom, 9)
    }
    private var pause: some View {
        HStack(spacing: 4) {
            ForEach(choices.indices, id: \.self) { i in
                let selected = app.pauseKind == i+1
                Button { app.pause(i+1) } label: {
                    Text(choices[i]).pfFont(11.5, .medium).lineLimit(1).minimumScaleFactor(0.9)
                        .foregroundStyle(selected ? t.accentText : t.text2)
                        .frame(maxWidth: .infinity).frame(height: 24)
                        .pfOutline(selected ? t.selection : t.window, selected ? t.accent : t.borderStrong, 6)
                }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
            }
        }.padding(.horizontal, 7).padding(.bottom, 8)
    }

    private func lastLink(_ url: URL, _ profile: BrowserProfile, _ date: Date) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            title("Last link")
            HStack(spacing: 9) {
                FaviconTile(host: url.host ?? "", size: 20)
                VStack(alignment: .leading, spacing: 1) {
                    Text((url.host ?? "") + url.path).pfFont(12.5).truncationMode(.tail)
                    TimelineView(.periodic(from: date, by: 60)) { context in
                        Text("\(profile.displayName) · \(relative(date, context.date))")
                            .pfFont(11.5).foregroundStyle(t.text3)
                    }
                }.lineLimit(1)
                Spacer(minLength: 0)
                Button { reopen.toggle() } label: {
                    Text("Reopen in…").pfFont(11.5).padding(.horizontal, 8).frame(height: 22)
                        .pfOutline(t.window, t.borderStrong, 6)
                }.buttonStyle(.plain).fixedSize()
            }.padding(.horizontal, 7).padding(.vertical, 6)
            if reopen {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(app.visible) { p in
                            Button {
                                reopen = false
                                closeMenu()
                                app.reopen(url, in: p)
                            } label: {
                                Avatar(profile: p, size: 26).padding(3).overlay {
                                    if p.id == profile.id { Circle().stroke(t.accent, lineWidth: 1.5) }
                                }
                            }.buttonStyle(.plain).accessibilityLabel("Reopen in \(p.displayName)")
                        }
                    }.padding(.horizontal, 7).padding(.vertical, 5)
                }
            }
        }
    }
    private func relative(_ date: Date, _ now: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return now.timeIntervalSince(date) < 60 ? "just now" : f.localizedString(for: date, relativeTo: now)
    }

    private func closeMenu() {
        NSApp.keyWindow?.orderOut(nil)
    }
    @ViewBuilder private var rows: some View {
        ForEach(Array(app.visible.enumerated()), id: \.element.id) { i, p in
            MenuRow(name: p.displayName, key: i < 9 ? "\(i+1)" : "", profile: p) {
                closeMenu()
                app.launch(nil, p)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if !app.routing { pause }
            if let last = app.last {
                separator
                lastLink(last.url, last.profile, last.date)
            }
            if !app.visible.isEmpty {
                separator
                title("New window in")
                if app.visible.count > 10 { ScrollView { VStack(spacing: 0) { rows } }.frame(height: 260) }
                else { rows }
            }
            separator
            MenuRow(name: "Rules…", key: "r") { closeMenu(); app.main("Rules") }
            MenuRow(name: "Profiles…", key: "p") { closeMenu(); app.main("Profiles") }
            MenuRow(name: "Settings…", key: ",") { closeMenu(); app.settings() }
            separator
            MenuRow(name: "Quit ProfileFlow", key: "q") { NSApp.terminate(nil) }
        }.padding(5).frame(width: 292).fixedSize(horizontal: false, vertical: true)
            .background(t.window, in: RoundedRectangle(cornerRadius: 11))
            .onDisappear { reopen = false }
    }
}

private struct MenuRow: View {
    @Environment(\.pf) private var t
    @State private var hovered = false
    @FocusState private var focus: Bool
    let name: String
    let key: String
    var profile: BrowserProfile? = nil
    let action: () -> Void
    var body: some View {
        let active = hovered || focus
        let button = Button(action: action) {
            HStack(spacing: 8) {
                if let profile { Avatar(profile: profile, size: 16) }
                Text(name).lineLimit(1)
                Spacer()
                if !key.isEmpty {
                    Text("⌘" + key.uppercased()).pfFont(12).foregroundStyle(active ? t.white.opacity(0.85) : t.text3)
                }
            }.foregroundStyle(active ? t.white : t.text).padding(.horizontal, 7)
                .frame(height: 26).background(active ? t.accent : Color.clear, in: RoundedRectangle(cornerRadius: 5))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).focused($focus).onHover { hovered = $0 }
        if let char = key.first { button.keyboardShortcut(KeyEquivalent(char), modifiers: .command) }
        else { button }
    }
}
