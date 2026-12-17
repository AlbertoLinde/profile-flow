import SwiftUI
import AppKit

extension Color {
    init(pf hex: String) {
        let v = UInt64(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0x52525B
        self.init(.sRGB, red: Double((v >> 16) & 255)/255,
                  green: Double((v >> 8) & 255)/255, blue: Double(v & 255)/255)
    }
}

struct PFColors {
    let sampleProfiles = [Color(pf: "2F63D0"),Color(pf: "C2410C"),Color(pf: "15803D")]
    let desk, window, sidebar, selection, navSelected, borderStrong, text, text2, text3: Color
    let accent, accentText, field, kbd, segmentOn, switchOff, green, amber, danger, scrim: Color
    var border: Color
    let white = Color.white
    let black = Color.black
    let tile = Color(pf: "1C1C1F")
    let branch = Color(pf: "9A9AF7")
    let isDark: Bool

    static let light = PFColors(dark: false)
    static let dark = PFColors(dark: true)
    init(dark: Bool) {
        isDark = dark
        func pair(_ a: String, _ b: String) -> Color { Color(pf: dark ? b : a) }
        desk = pair("E4E4E8","0F0F11")
        window = pair("FFFFFF","1C1C1F")
        sidebar = pair("F6F6F7","17171A")
        selection = pair("ECECFB","2B2B47")
        navSelected = pair("E7E7EB","2A2A2F")
        border = pair("E6E6E9","2D2D32")
        borderStrong = pair("D4D4D9","3C3C43")
        text = pair("18181B","EDEDEF")
        text2 = pair("52525B","B4B4BC")
        text3 = pair("6B6B75","8E8E98")
        accent = pair("5B5BD6","5E5EE0")
        accentText = pair("4747C2","A9A9F8")
        field = pair("EFEFF2","26262A")
        kbd = pair("F4F4F5","29292E")
        segmentOn = pair("FFFFFF","3A3A41")
        switchOff = pair("D9D9DE","3F3F46")
        green = pair("16A34A","22C55E")
        amber = pair("D97706","F59E0B")
        danger = pair("DC2626","F87171")
        scrim = dark ? Color.black.opacity(0.45) : Color(pf: "18181B").opacity(0.18)
    }
    func favicon(_ host: String) -> Color {
        let colors = ["slack.com":"3F1D45","github.com":"24292F","figma.com":"2C2C2C",
                      "notion.so":"191919","linear.app":"4B53B8","youtube.com":"C00000","netflix.com":"9F0712","arxiv.org":"A01818","atlassian.net":"1868DB","hubspot.com":"C2410C","icloud.com":"3A73D6","google.com":"2F63D0"]
        return Color(pf: colors[host] ?? "52525B")
    }
}

private struct Palette: EnvironmentKey { static let defaultValue = PFColors.light }
extension EnvironmentValues {
    var pf: PFColors {
        get { self[Palette.self] }
        set { self[Palette.self] = newValue }
    }
}

struct Themed<Content: View>: View {
    @Environment(\.colorScheme) var scheme
    @Environment(\.colorSchemeContrast) var contrast
    @Environment(\.accessibilityReduceMotion) var reduced
    @ViewBuilder let content: () -> Content
    var palette: PFColors {
        var p = scheme == .dark ? PFColors.dark : .light
        if contrast == .increased { p.border = p.borderStrong }
        return p
    }
    var body: some View {
        content().pfFont().foregroundStyle(palette.text).tint(palette.accent)
            .environment(\.pf, palette)
            .transaction { if reduced { $0.animation = nil } }
    }
}

extension View {
    func pfFont(_ size: CGFloat = 13, _ weight: Font.Weight = .regular) -> some View {
        font(.system(size: size, weight: weight))
    }
    func pfOutline(_ fill: Color, _ stroke: Color, _ radius: CGFloat) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(stroke, lineWidth: 1).allowsHitTesting(false))
    }
}

struct Logo: View {
    let size: CGFloat
    var body: some View {
        Image("Logo").resizable().frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 17/72)).accessibilityHidden(true)
    }
}

struct PFSwitch: View {
    @Environment(\.pf) private var t
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Binding var on: Bool
    var small = false
    var body: some View {
        Button { on.toggle() } label: {
            Circle().fill(t.white).shadow(color: t.black.opacity(0.25), radius: 2, y: 1)
                .frame(width: small ? 13 : 16, height: small ? 13 : 16).padding(2)
                .frame(width: small ? 28 : 32, alignment: on ? .trailing : .leading)
                .background(on ? t.accent : t.switchOff, in: Capsule())
                .animation(reduced ? nil : .spring(response: 0.25, dampingFraction: 0.8), value: on)
        }.buttonStyle(.plain)
        .accessibilityRepresentation { Toggle("Enabled", isOn: $on) }
    }
}

struct PFCheckbox: View {
    @Environment(\.pf) private var t
    @Binding var on: Bool
    let label: String
    var body: some View {
        Button { on.toggle() } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark").pfFont(11, .bold).foregroundStyle(t.white)
                    .opacity(on ? 1 : 0).frame(width: 16, height: 16)
                    .pfOutline(on ? t.accent : t.window, on ? t.accent : t.borderStrong, 4)
                if !label.isEmpty { Text(label) }
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityRepresentation { Toggle(label, isOn: $on) }
    }
}

struct PFSegmented: View {
    @Environment(\.pf) private var t
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Namespace private var slide
    let labels: [String]
    @Binding var index: Int
    var body: some View {
        HStack(spacing: 2) {
            ForEach(labels.indices, id: \.self) { i in
                Button { index = i } label: {
                    Text(labels[i]).pfFont(12, index == i ? .semibold : .medium)
                        .foregroundStyle(index == i ? t.text : t.text2)
                        .lineLimit(1).frame(maxWidth: .infinity).frame(height: 24)
                        .background {
                            if index == i {
                                RoundedRectangle(cornerRadius: 5).fill(t.segmentOn)
                                    .shadow(color: t.black.opacity(t.isDark ? 0 : 0.10), radius: 2, y: 1)
                                    .matchedGeometryEffect(id: "thumb", in: slide)
                            }
                        }.contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(index == i ? .isSelected : [])
            }
        }.padding(2).background(t.field, in: RoundedRectangle(cornerRadius: 7))
        .animation(reduced ? nil : .spring(response: 0.25, dampingFraction: 0.8), value: index)
    }
}

struct PFButton: ButtonStyle {
    @Environment(\.pf) private var t
    @Environment(\.isEnabled) private var enabled
    var primary = false
    var danger = false
    var height: CGFloat = 28
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.pfFont(height == 30 ? 13 : 12.5, primary ? .medium : .regular)
            .foregroundStyle(primary ? t.white : (danger ? t.danger : t.text))
            .padding(.horizontal, height == 30 ? 16 : 12).frame(height: height)
            .pfOutline(primary ? t.accent : t.window, primary ? t.accent : t.borderStrong, 7)
            .contentShape(Rectangle()).opacity(!enabled ? 0.45 : configuration.isPressed ? 0.72 : 1)
    }
}

struct Kbd: View {
    @Environment(\.pf) private var t
    let label: String
    var size: CGFloat
    init(_ label: String, size: CGFloat = 18) { self.label = label; self.size = size }
    var body: some View {
        Text(label).pfFont(size > 18 ? 11 : 10.5).foregroundStyle(t.text2)
            .padding(.horizontal, 4).frame(minWidth: size, minHeight: size)
            .pfOutline(t.kbd, t.border, 4)
    }
}

struct Avatar: View {
    @Environment(\.pf) private var t
    let profile: BrowserProfile
    let size: CGFloat
    var badge = false
    @State private var photo: NSImage?
    var body: some View {
        ZStack {
            Circle().fill(Color(pf: profile.colorHex))
            if let photo {
                Image(nsImage: photo).resizable().scaledToFill().clipShape(Circle())
            } else {
                Text(String(profile.displayName.prefix(1)).uppercased())
                    .pfFont(size < 20 ? 9 : min(13, max(10, size * 0.42)), .semibold)
                    .foregroundStyle(t.white)
            }
        }.frame(width: size, height: size).clipped()
        .overlay(alignment: .bottomTrailing) {
            if badge {
                Group {
                    if let path = profile.appURL?.path {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable()
                    } else {
                        Text(String(profile.browser.prefix(1))).pfFont(9, .bold).foregroundStyle(t.text2)
                    }
                }.frame(width: 14, height: 14).pfOutline(t.window, t.borderStrong, 4).offset(x: 4, y: 3)
            }
        }.accessibilityHidden(true)
        .task(id: profile.avatarURL) {
            photo = nil
            guard let url = profile.avatarURL else { return }
            let bytes = await Task.detached(priority: .utility) { try? Data(contentsOf: url) }.value
            if !Task.isCancelled, let bytes { photo = NSImage(data: bytes) }
        }
    }
}

