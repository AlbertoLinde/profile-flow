import SwiftUI
import AppKit

struct OnboardingView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.pf) private var t
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = 0

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch step {
                case 0: welcome
                case 1: defaultBrowser
                case 2: profiles
                case 3: walkthrough
                default: done
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if step < 4 { footer }
        }
        .frame(width: 760, height: 600).pfFont().foregroundStyle(t.text).background(t.window)
        .ignoresSafeArea()
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: step)
        .onChange(of: step) { _, value in
            if value == 2 { app.rescan() }
            if value == 4 { app.markComplete() }
        }
        .task(id: step) {
            guard step == 4 else { return }
            do { try await Task.sleep(for: .seconds(2)); app.finish() } catch {}
        }
        .onDisappear { step = 0 }
    }

    private func heading(_ title: String, _ detail: String, width: CGFloat = 460) -> some View {
        VStack(spacing: step < 2 ? 12 : 10) {
            Text(title).tracking(step == 0 ? -0.52 : -0.48)
                .pfFont(step == 0 ? 26 : 24, .semibold).accessibilityAddTraits(.isHeader)
            Text(detail).pfFont(14).foregroundStyle(t.text2).lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }.multilineTextAlignment(.center).frame(width: width)
    }

    private var welcome: some View {
        VStack(spacing: 0) {
            Logo(size: 72).padding(.bottom, 16)
            heading("Every link, in the right profile", "ProfileFlow sits between your apps and your browsers. Choose a profile once, and it remembers where each site belongs.")
            PickerShortcutEditor().padding(.top, 18)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(["No setup — rules are learned as you click links",
                         "Works with Chrome, Firefox, Edge, Brave and Safari",
                         "Lives quietly in your menu bar"], id: \.self) { text in
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark").pfFont(13, .semibold)
                            .foregroundStyle(t.accentText).frame(width: 16)
                        Text(text)
                    }
                }
            }.padding(.top, 8)
        }
    }

    private var defaultBrowser: some View {
        let current = NSWorkspace.shared.urlForApplication(toOpen: URL(string: "https://example.com")!)
        return VStack(spacing: 0) {
            heading("Make ProfileFlow your default browser", "macOS sends every link here first. Your browsers stay exactly as they are — ProfileFlow only decides which profile opens.", width: 480)
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Default web browser").pfFont(12).foregroundStyle(t.text3)
                    Text(app.isDefault ? "ProfileFlow" : (current?.deletingPathExtension().lastPathComponent ?? "—"))
                        .pfFont(15, .semibold).lineLimit(1)
                }
                Spacer()
                if app.isDefault {
                    Label("Done", systemImage: "checkmark.circle.fill").foregroundStyle(t.green)
                } else {
                    Button("Set as Default") { app.makeDefault() }.buttonStyle(PFButton(primary: true, height: 30))
                }
            }.padding(16).frame(width: 400).pfOutline(t.window, t.border, 12).padding(.top, 28)
            Text("You can switch back any time in System Settings › Desktop & Dock.")
                .pfFont(12).foregroundStyle(t.text3).padding(.top, 14)
        }
    }

    private var profiles: some View {
        VStack(spacing: 22) {
            heading(app.scanning ? "Looking for browser profiles…" : "Found \(app.profiles.count) profiles",
                    app.scanning ? "Checking Chrome, Firefox, Edge, Brave and Safari." :
                    "Untick any you never use — they won’t appear in the picker. \(app.visible.count) selected.", width: 480)
            if !app.profiles.isEmpty {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(app.profiles) { p in
                            if app.profiles.first?.id != p.id {
                                Rectangle().fill(t.border).frame(height: 1)
                            }
                            Button {
                                if let i = app.profiles.firstIndex(where: { $0.id == p.id }) {
                                    app.profiles[i].isVisible.toggle()
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    Avatar(profile: p, size: 26)
                                    HStack(spacing: 5) {
                                        Text(p.displayName).pfFont(13, .medium).layoutPriority(1)
                                        Text([p.browser, p.account].compactMap { $0 }.joined(separator: " · "))
                                            .pfFont(12).foregroundStyle(t.text3)
                                    }.lineLimit(1)
                                    Spacer(minLength: 0)
                                    Image(systemName: "checkmark").pfFont(11, .bold).foregroundStyle(t.white)
                                        .opacity(p.isVisible ? 1 : 0).frame(width: 16, height: 16)
                                        .pfOutline(p.isVisible ? t.accent : t.window, p.isVisible ? t.accent : t.borderStrong, 4)
                                }.frame(height: 46).padding(.horizontal, 14).contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityValue(p.isVisible ? "Selected" : "Hidden")
                        }
                    }
                }
                .frame(width: 420, height: min(CGFloat(app.profiles.count) * 47, 300))
                .pfOutline(t.window, t.border, 12).clipShape(RoundedRectangle(cornerRadius: 12))
                .opacity(app.scanning ? 0.5 : 1)
            }
        }
    }

    private func example<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 10) {
            content().pfFont(12).frame(width: 164, height: 104).pfOutline(t.sidebar, t.border, 10)
            Text(title).pfFont(12.5, .medium)
        }
    }

    private var arrow: some View {
        Image(systemName: "chevron.right").pfFont(12).foregroundStyle(t.text3)
            .frame(width: 16, height: 16).padding(.top, 44)
    }

    private func exampleProfile(_ index: Int) -> some View {
        HStack(spacing: 7) {
            Circle().fill(t.sampleProfiles[index]).frame(width: 16, height: 16)
            Text(["Work", "Personal", "Client · Halcyon"][index])
        }
    }

    private var walkthrough: some View {
        VStack(spacing: 28) {
            heading("Pick once. That’s it.", "When a link has no rule yet, a small picker asks where it should open. Your answer becomes a rule, so the next link opens instantly.")
            HStack(alignment: .top, spacing: 10) {
                example("You click a link") {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mail · from Jonas").pfFont(11).foregroundStyle(t.text3).padding(.bottom, 4)
                        Text("Latest frames are here:")
                        Text(verbatim: "figma.com/design/Kx2…").underline().foregroundStyle(t.accentText)
                    }.frame(width: 140, height: 80, alignment: .topLeading)
                }
                arrow
                example("You pick a profile") {
                    VStack(spacing: 3) {
                        ForEach(0..<3, id: \.self) { i in
                            exampleProfile(i).pfFont(12, i == 2 ? .medium : .regular)
                                .padding(.horizontal, 6).frame(width: 148, height: 26, alignment: .leading)
                                .background(i == 2 ? t.selection : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
                arrow
                example("Next time, it’s instant") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("New rule").pfFont(11).foregroundStyle(t.text3)
                        Text(verbatim: "figma.com/design/*").font(.system(size: 11.5, design: .monospaced))
                        exampleProfile(2)
                    }.frame(width: 140, alignment: .leading)
                }
            }
        }
    }

    private var done: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.circle.fill").pfFont(56).foregroundStyle(t.green)
            heading("You’re all set", "ProfileFlow is running in your menu bar. Go ahead and click a link — you’ll only be asked about sites it hasn’t seen yet.", width: 440)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle()).onTapGesture { app.finish() }
        .accessibilityAction { app.finish() }
    }

    private var footer: some View {
        let next = ["Get started", app.isDefault ? "Continue" : "Skip for now", "Continue", "Start using ProfileFlow"]
        return HStack(spacing: 8) {
            HStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule().fill(step == i ? t.accent : t.borderStrong).frame(width: step == i ? 18 : 6, height: 6)
                }
            }.accessibilityElement(children: .ignore).accessibilityLabel("Step \(step + 1) of 4")
            Spacer()
            if step > 0 {
                Button("Back") { step = max(0, step - 1) }.buttonStyle(PFButton(height: 30))
            }
            Button(next[min(step, 3)]) { step = min(4, step + 1) }
                .buttonStyle(PFButton(primary: true, height: 30)).keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 20).frame(height: 64).background(t.sidebar)
        .overlay(alignment: .top) { Rectangle().fill(t.border).frame(height: 1) }
    }
}

private struct PickerShortcutEditor: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.pf) private var t
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var monitor: Any?
    @State private var message = ""
    @State private var saved = false
    @State private var pressed = Set<Int>()
    @State private var replay = 0

    private var listening: Bool { monitor != nil }
    private var label: String { app.shortcuts.first ?? "⌥⌘L" }
    private var keys: [String] {
        if label == "Unavailable" { return ["Set shortcut"] }
        let modifiers = label.prefix { "⌃⌥⇧⌘".contains($0) }
        return modifiers.map { String($0) } + [String(label.dropFirst(modifiers.count))]
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("Open a copied link in the profile picker").pfFont(14, .semibold)
            Button(action: toggle) {
                HStack(spacing: 10) {
                    ForEach(keys.indices, id: \.self) { i in
                        keycap(keys[i], accent: i == keys.count - 1, down: listening || pressed.contains(i))
                    }
                }.padding(.top, 12).padding(.bottom, 18).padding(.horizontal, 12).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Change shortcut for copied links")
            .accessibilityValue(label)
            Text(message.isEmpty ? "Click the keys to change your shortcut." : message)
                .pfFont(13).foregroundStyle(saved ? t.green : t.accentText).frame(height: 20)
            Button("Restore default") {
                stop()
                save { try app.resetPickerShortcut() }
            }.buttonStyle(.plain).pfFont(12).foregroundStyle(t.accentText)
                .frame(height: 26).opacity(label == "⌥⌘L" ? 0 : 1)
                .disabled(label == "⌥⌘L").accessibilityHidden(label == "⌥⌘L")
        }
        .task(id: replay) {
            pressed.removeAll()
            guard !reduce, !listening else { return }
            do {
                for _ in 0..<2 {
                    try await Task.sleep(for: .milliseconds(260))
                    for i in keys.indices {
                        pressed.insert(i)
                        try await Task.sleep(for: .milliseconds(130))
                    }
                    try await Task.sleep(for: .milliseconds(170))
                    pressed.removeAll()
                    try await Task.sleep(for: .milliseconds(1100))
                }
            } catch {}
        }
        .onDisappear { stop() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            if listening { stop() }
        }
    }

    private func keycap(_ name: String, accent: Bool, down: Bool) -> some View {
        let rim = accent ? Color(pf: "4242AD") : t.borderStrong
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let colors = accent ? [Color(pf: "8585F4"), Color(pf: "5656CF")] : [t.segmentOn, t.field]
        let depth: CGFloat = down && !reduce ? 4 : 0
        return Text(name).pfFont(name.count > 1 ? 15 : 23, .semibold)
            .foregroundStyle(accent ? t.white : t.text).padding(.horizontal, 12).frame(minWidth: 58, minHeight: 53)
            .background(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom), in: shape)
            .overlay(shape.stroke(listening ? t.branch : rim, lineWidth: 1))
            .background(shape.fill(rim).offset(y: 5 - depth))
            .shadow(color: down ? t.accent.opacity(0.35) : .black.opacity(0.13), radius: 5, y: down ? 0 : 7)
            .offset(y: depth).animation(reduce ? nil : .spring(response: 0.26, dampingFraction: 0.68), value: down)
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        message = ""
        saved = false
    }

    private func save(_ action: () throws -> Void) {
        do {
            try action()
            saved = true
            message = "Shortcut saved. Click the keys to change it."
            replay += 1
        } catch { message = error.localizedDescription }
    }

    private func toggle() {
        if listening { stop(); return }
        saved = false
        message = "Press a shortcut with ⌘, ⌥ or ⌃. Esc to cancel."
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.isARepeat { return nil }
            if event.keyCode == 53 { stop(); return nil }
            if event.keyCode == 48 { stop(); return event }
            guard !event.modifierFlags.intersection([.command, .option, .control]).isEmpty else {
                message = "Include ⌘, ⌥ or ⌃. Esc to cancel."
                return nil
            }
            stop()
            save { try app.record(0, event: event) }
            return nil
        }
        replay += 1
    }
}
