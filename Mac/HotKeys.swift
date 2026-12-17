import AppKit
import Carbon.HIToolbox

private let pfSignature: OSType = 0x50464C57

// Carbon hot keys are system registrations, not a keyboard monitor. They do
// not require Accessibility or Input Monitoring access.
final class HotKeys {
    private struct Key: Codable {
        let code: UInt32
        let flags: UInt32
        let label: String
    }
    private var keys = [
        Key(code: UInt32(kVK_ANSI_L), flags: UInt32(optionKey | cmdKey), label: "⌥⌘L"),
        Key(code: UInt32(kVK_ANSI_P), flags: UInt32(controlKey | optionKey), label: "⌃⌥P"),
        Key(code: UInt32(kVK_ANSI_R), flags: UInt32(optionKey | cmdKey), label: "⌥⌘R")
    ]
    private var refs = [EventHotKeyRef?](repeating: nil, count: 3)
    private var handler: EventHandlerRef?
    private let action: (Int) -> Void
    var labels: [String] { keys.indices.map { refs[$0] == nil ? "Unavailable" : keys[$0].label } }

    init(action: @escaping (Int) -> Void) {
        self.action = action
        if let data = UserDefaults.standard.data(forKey: "shortcuts"),
           let saved = try? JSONDecoder().decode([Key].self, from: data), saved.count == keys.count {
            keys = saved
        }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context, let event else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID(signature: 0, id: 0)
            let result = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                           EventParamType(typeEventHotKeyID), nil,
                                           MemoryLayout<EventHotKeyID>.size, nil, &key)
            guard result == noErr, key.signature == pfSignature else { return OSStatus(eventNotHandledErr) }
            let owner = Unmanaged<HotKeys>.fromOpaque(context).takeUnretainedValue()
            let index = Int(key.id)
            DispatchQueue.main.async { owner.action(index) }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        for i in keys.indices { refs[i] = register(keys[i], index: i) }
    }

    private func register(_ key: Key, index: Int) -> EventHotKeyRef? {
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: pfSignature, id: UInt32(index))
        guard RegisterEventHotKey(key.code, key.flags, id, GetApplicationEventTarget(), 0, &ref) == noErr else { return nil }
        return ref
    }

    func record(_ index: Int, event: NSEvent) throws {
        let mods = event.modifierFlags
        var flags: UInt32 = 0
        var label = ""
        if mods.contains(.control) { flags |= UInt32(controlKey); label += "⌃" }
        if mods.contains(.option) { flags |= UInt32(optionKey); label += "⌥" }
        if mods.contains(.shift) { flags |= UInt32(shiftKey); label += "⇧" }
        if mods.contains(.command) { flags |= UInt32(cmdKey); label += "⌘" }
        guard keys.indices.contains(index), !mods.intersection([.command, .control, .option]).isEmpty,
              let name = event.charactersIgnoringModifiers?.uppercased(), !name.isEmpty else {
            throw NSError(domain: "ProfileFlow", code: 1, userInfo: [NSLocalizedDescriptionKey: "Include Command, Option or Control."])
        }
        try replace(index, with: Key(code: UInt32(event.keyCode), flags: flags, label: label + name))
    }

    func resetPicker() throws {
        try replace(0, with: Key(code: UInt32(kVK_ANSI_L), flags: UInt32(optionKey | cmdKey), label: "⌥⌘L"))
    }

    private func replace(_ index: Int, with key: Key) throws {
        if keys.indices.contains(where: { $0 != index && keys[$0].code == key.code && keys[$0].flags == key.flags }) {
            throw NSError(domain: "ProfileFlow", code: 3, userInfo: [NSLocalizedDescriptionKey: "Already used by ProfileFlow. Choose another shortcut."])
        }
        if key.code == keys[index].code && key.flags == keys[index].flags && refs[index] != nil { return }
        guard let next = register(key, index: index) else {
            throw NSError(domain: "ProfileFlow", code: 2, userInfo: [NSLocalizedDescriptionKey: "That shortcut is already in use."])
        }
        if let old = refs[index] { UnregisterEventHotKey(old) }
        refs[index] = next
        keys[index] = key
        UserDefaults.standard.set(try JSONEncoder().encode(keys), forKey: "shortcuts")
    }

    deinit {
        for case let ref? in refs { UnregisterEventHotKey(ref) }
        if let handler { RemoveEventHandler(handler) }
    }
}
