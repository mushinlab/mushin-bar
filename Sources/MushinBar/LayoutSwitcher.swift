import AppKit
import Carbon
import MushinBarCore

struct InputLayout {
    let id: String
    let name: String
}

final class LayoutSwitcher {
    private static let pairKey = "layoutPair"
    private let clipboard: ClipboardHistory

    init(clipboard: ClipboardHistory) {
        self.clipboard = clipboard
    }

    static var available: [InputLayout] {
        sources([kTISPropertyInputSourceType: kTISTypeKeyboardLayout]).compactMap { source in
            guard let id = string(source, kTISPropertyInputSourceID),
                  let name = string(source, kTISPropertyLocalizedName) else { return nil }
            return InputLayout(id: id, name: name)
        }
    }

    static var pair: [String] {
        get {
            let ids = available.map(\.id)
            let saved = UserDefaults.standard.stringArray(forKey: pairKey) ?? []
            return saved.count == 2 && saved.allSatisfy(ids.contains) ? saved : Array(ids.prefix(2))
        }
        set { UserDefaults.standard.set(newValue, forKey: pairKey) }
    }

    func convertSelection() {
        let trusted = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
        let ids = Self.pair
        guard trusted, ids.count == 2,
              let first = Self.characters(ids[0]), let second = Self.characters(ids[1]) else { return }
        let pairs = zip(first, second).compactMap { a, b -> (Character, Character)? in
            guard let a, let b, a != b, !a.isWhitespace, !b.isWhitespace else { return nil }
            return (a, b)
        }

        let pasteboard = NSPasteboard.general
        let saved = ClipboardItem(pasteboard)
        let before = pasteboard.changeCount
        clipboard.isPaused = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            Self.press(kVK_ANSI_C)
            self.waitForCopy(since: before, attempts: 10) { text in
                guard let text else {
                    self.clipboard.isPaused = false
                    return
                }
                pasteboard.clearContents()
                pasteboard.setString(KeyboardLayout.swap(text, pairs: pairs), forType: .string)
                Self.press(kVK_ANSI_V)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    if let saved { self.clipboard.copy(saved) } else { pasteboard.clearContents() }
                    self.clipboard.isPaused = false
                }
            }
        }
    }

    private func waitForCopy(since count: Int, attempts: Int, then: @escaping (String?) -> Void) {
        let pasteboard = NSPasteboard.general
        if pasteboard.changeCount != count { return then(pasteboard.string(forType: .string)) }
        guard attempts > 0 else { return then(nil) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            self.waitForCopy(since: count, attempts: attempts - 1, then: then)
        }
    }

    private static func press(_ key: Int) {
        let source = CGEventSource(stateID: .combinedSessionState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(key), keyDown: down)
            event?.flags = .maskCommand
            event?.post(tap: .cghidEventTap)
        }
    }

    private static func characters(_ id: String) -> [Character?]? {
        guard let source = sources([kTISPropertyInputSourceID: id]).first,
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        return data.withUnsafeBytes { buffer in
            let layout = buffer.baseAddress!.assumingMemoryBound(to: UCKeyboardLayout.self)
            return [0, UInt32(shiftKey >> 8)].flatMap { modifiers in
                (0...50).map { keyCode -> Character? in
                    var deadKeys: UInt32 = 0
                    var chars = [UniChar](repeating: 0, count: 4)
                    var length = 0
                    let status = UCKeyTranslate(
                        layout, UInt16(keyCode), UInt16(kUCKeyActionDown), modifiers, UInt32(LMGetKbdType()),
                        OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, chars.count, &length, &chars
                    )
                    guard status == noErr, length == 1 else { return nil }
                    return Character(String(utf16CodeUnits: chars, count: 1))
                }
            }
        }
    }

    private static func sources(_ filter: [CFString: Any]) -> [TISInputSource] {
        TISCreateInputSourceList(filter as CFDictionary, false)?.takeRetainedValue() as? [TISInputSource] ?? []
    }

    private static func string(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let pointer = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
    }
}
