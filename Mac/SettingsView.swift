import SwiftUI
import AppKit

struct SettingsView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.pf) private var t
    @State private var tab = 0
    @State private var recording: Int?
    @State private var monitor: Any?
    @State private var issue = ""
    @State private var confirmReset = false

    private let names = ["General", "Shortcuts", "Rules"]
    private let symbols = ["gearshape", "keyboard", "arrow.up.arrow.down"]

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                Text(names[tab]).pfFont(13, .semibold).frame(height: 20)
                HStack(spacing: 4) {
                    ForEach(names.indices, id: \.self) { i in
                        Button {
                            stopRecording()
                            tab = i
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: symbols[i]).pfFont(20).frame(height: 22)
                                Text(names[i]).pfFont(11.5)
                            }
                            .frame(width: 76, height: 50)
                            .foregroundStyle(tab == i ? t.accentText : t.text2)
                            .background(tab == i ? t.navSelected : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityAddTraits(tab == i ? .isSelected : [])
                    }
                }
            }.padding(.top, 10).padding(.bottom, 8).frame(maxWidth: .infinity).background(t.window)
            line
            VStack(spacing: 18) {
                switch tab {
                case 0: general
                case 1: shortcuts
                default: rules
                }
            }.frame(width: 600).padding(.top, 20).padding(.bottom, 28)
        }
        .pfFont().foregroundStyle(t.text).frame(width: 760).background(t.sidebar)
        .ignoresSafeArea(.container, edges: .top)
        .onDisappear { stopRecording() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stopRecording() }
        .alert("Shortcut unavailable", isPresented: Binding(get: { !issue.isEmpty }, set: { if !$0 { issue = "" } })) {
            Button("OK") { issue = "" }
        } message: { Text(issue) }
    }

    private var line: some View { Rectangle().fill(t.border).frame(height: 1) }

    private func row<Control: View>(_ name: String, _ detail: String = "", status: Bool = false,
                                    @ViewBuilder control: () -> Control) -> some View {
        HStack(spacing: 16) {
            if status {
                Image(systemName: app.isDefault ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .pfFont(18).foregroundStyle(app.isDefault ? t.green : t.amber)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(name).pfFont()
                if !detail.isEmpty {
                    Text(detail).pfFont(11.5).foregroundStyle(t.text3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            control().accessibilityLabel(name)
        }.padding(.horizontal, 12).padding(.vertical, 9).frame(minHeight: 44)
    }

    private func popup(_ options: [String], _ selection: Binding<Int>) -> some View {
        Menu {
            ForEach(options.indices, id: \.self) { i in
                Button { selection.wrappedValue = i } label: {
                    if selection.wrappedValue == i { Label(options[i], systemImage: "checkmark") }
                    else { Text(options[i]) }
                }
            }
        } label: {
            HStack(spacing: 10) {
                Text(options.indices.contains(selection.wrappedValue) ? options[selection.wrappedValue] : "—")
                    .pfFont(12.5).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").pfFont(10).foregroundStyle(t.text3)
            }.padding(.horizontal, 9).frame(height: 26).pfOutline(t.window, t.borderStrong, 6)
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().disabled(options.isEmpty)
    }

    @ViewBuilder private var general: some View {
        PFCard(title: "Default browser") {
            row(app.isDefault ? "ProfileFlow is your default browser" : "ProfileFlow isn’t your default browser",
                "Links from Mail, Slack and every other app come here first.", status: true) {
                if app.isDefault {
                    Button("System Settings…") { app.openSystem() }.buttonStyle(PFButton())
                } else {
                    Button("Make Default") { app.makeDefault() }.buttonStyle(PFButton(primary: true))
                }
            }
        }
        PFCard(title: "Routing") {
            row("When no rule matches") {
                popup(["Ask with Profile Picker", "Open in fallback profile", "Open in last used profile", "Only ask with ⌥ + click"], $app.unknown)
            }
            line
            row("Fallback profile", "Used for direct opening when no rule matches") {
                popup(app.profiles.map { $0.displayName == $0.browser ? $0.displayName : "\($0.displayName) · \($0.browser)" },
                      Binding(get: { app.profiles.firstIndex { $0.id == app.fallback } ?? 0 },
                              set: { if app.profiles.indices.contains($0) { app.fallback = app.profiles[$0].id } }))
            }
            line
            row("Suggested match for new rules", "Smart picks subdomains for workspaces, domains elsewhere") {
                popup(["Smart (recommended)"] + MatchType.allCases.map(\.label), $app.scope)
            }
            if app.unknown != 3 {
                line
                row("Hold ⌥ while clicking to always ask") { PFSwitch(on: $app.alt) }
            }
        }
        PFCard(title: "System") {
            row("Launch at login") { PFSwitch(on: $app.login) }
            line
            row("Show in menu bar", "Quick access to pause, profiles and rules") { PFSwitch(on: $app.menubar) }
        }
        PFCard(title: "Appearance") {
            row("Theme") {
                PFSegmented(labels: ["System", "Light", "Dark"], index: $app.appearance).frame(width: 212)
            }
        }
    }

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = nil
    }

    private func startRecording(_ index: Int) {
        let cancel = recording == index
        stopRecording()
        guard !cancel else { return }
        recording = index
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            stopRecording()
            if event.keyCode != 53 {
                do { try app.record(index, event: event) }
                catch { issue = error.localizedDescription }
            }
            return nil
        }
    }

    private func keys(_ values: [String]) -> some View {
        HStack(spacing: 4) {
            ForEach(values.indices, id: \.self) { i in Kbd(values[i]) }
        }
    }

    @ViewBuilder private var shortcuts: some View {
        let labels = ["Show picker for copied link", "Pause or resume routing", "Open Rules"]
        PFCard(title: "Global") {
            ForEach(labels.indices, id: \.self) { i in
                if i > 0 { line }
                row(labels[i]) {
                    Button { startRecording(i) } label: {
                        HStack {
                            if recording == i {
                                Text("Type shortcut…").pfFont(12).foregroundStyle(t.accentText)
                            } else if app.shortcuts.indices.contains(i) {
                                keys(app.shortcuts[i].filter { !$0.isWhitespace }.map { String($0) })
                            }
                        }.padding(.horizontal, 8).frame(minWidth: 100, minHeight: 28)
                            .pfOutline(recording == i ? t.selection : t.window, recording == i ? t.accent : t.borderStrong, 6)
                    }.buttonStyle(.plain)
                }
            }
            line
            row("Welcome screen") {
                Button("Show welcome") { stopRecording(); app.showWelcome() }.buttonStyle(PFButton())
            }
        }
        PFCard(title: "In the Profile Picker") {
            row("Open in profile") { keys(["1", "–", "9"]) }
            line
            row("Move selection") { keys(["↑", "↓"]) }
            line
            row("Open and remember") { keys(["↩"]) }
            line
            row("Open once, don’t remember") { keys(["⌘", "↩"]) }
            line
            row("Next match scope") { keys(["⇥"]) }
            line
            row("Cancel") { keys(["esc"]) }
        }
    }

    @ViewBuilder private var rules: some View {
        PFCard(title: "Import & export") {
            row("Import rules", "From a ProfileFlow .json file. Existing rules are kept.") {
                Button("Import…") { app.importRules() }.buttonStyle(PFButton())
            }
            line
            row("Export rules", app.exportMessage.isEmpty ? "All \(app.rules.count) rules and your profile names, as .json" : app.exportMessage) {
                Button("Export…") { app.exportRules() }.buttonStyle(PFButton())
            }
        }
        PFCard(title: "Reset") {
            row("Delete all rules", "Profiles are kept. The picker will ask again for every site.") {
                Button("Delete All…") { confirmReset = true }.buttonStyle(PFButton(danger: true)).disabled(app.rules.isEmpty)
            }
        }
        .alert("Delete all rules?", isPresented: $confirmReset) {
            Button("Cancel", role: .cancel) {}
            Button("Delete All", role: .destructive) { app.rules.removeAll() }
        } message: { Text("Profiles are kept. This cannot be undone.") }
    }
}
