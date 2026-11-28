import AppKit
import Carbon

/// The fix button: ⌥⇧Space turns the selected text, or with no selection the trailing run of the line typed in the
/// wrong layout, into the right one. Pressed again within 5 s with nothing typed in between, it puts the line back.
final class FixHotKey {
    static var shared: FixHotKey?
    /// The language now typed and the words that were fixed (empty when the press only restored the line).
    var onFix: (Lang, [String]) -> Void = { _, _ in }
    /// Word lists for the tail rule: nil when it cannot tell. Set by the app model.
    var isKnown: (String, Lang) -> Bool? = { _, _ in nil }

    /// The last fix, kept for the toggle back (the pasted text itself, never stored anywhere but memory).
    private struct LastFix {
        var original: String
        var fixed: String
        var wasSelection: Bool
        var originalLang: Lang
        var at: Date
    }
    private static let toggleWindow: TimeInterval = 5
    private var lastFix: LastFix?

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var converter: LayoutConverter?

    func register() {
        guard hotKeyRef == nil else { return }
        FixHotKey.shared = self
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let handler: EventHandlerUPP = { _, _, _ in
            MainActor.assumeIsolated { FixHotKey.shared?.fire() }
            return noErr
        }
        InstallEventHandler(GetApplicationEventTarget(), handler, 1, &type, nil, &handlerRef)
        let id = EventHotKeyID(signature: OSType(0x414C_4E47), id: 1)   // "ALNG"
        RegisterEventHotKey(UInt32(kVK_Space), UInt32(optionKey | shiftKey), id, GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    /// A key or click that is not ours: the line may have changed, so the toggle back is off.
    /// The hotkey's own chord is ignored (it may reach the monitor too).
    func noteInput(_ event: NSEvent) {
        if event.type == .keyDown, Int(event.keyCode) == kVK_Space,
           event.modifierFlags.contains([.option, .shift]) { return }
        lastFix = nil
    }

    /// His fingers are still on ⌥⇧ when the hotkey fires; wait until they are up (max 0.5 s) before posting ⌘C.
    private func fire(waited: Int = 0) {
        guard AXIsProcessTrusted() else { return }
        if waited < 25, !NSEvent.modifierFlags.intersection([.option, .shift, .command, .control]).isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) { self.fire(waited: waited + 1) }
            return
        }
        if converter == nil { converter = LayoutConverter() }
        guard let converter else { return }
        let pasteboard = NSPasteboard.general
        let saved = Self.snapshot(pasteboard)

        let hasSelection = NSWorkspace.shared.frontmostApplication
            .flatMap { AX.focusedElement(pid: $0.processIdentifier) }
            .map { !AX.string($0, kAXSelectedTextAttribute).isEmpty } ?? false
        let previous = lastFix.flatMap { Date().timeIntervalSince($0.at) <= Self.toggleWindow ? $0 : nil }
        lastFix = nil
        let restoring = previous != nil && !hasSelection
        if !hasSelection {
            if let previous, restoring, previous.wasSelection {
                // Reselect the pasted text (no line to select to): one Shift+Left per character.
                for _ in 0..<min(previous.fixed.count, 500) { Self.press(UInt16(kVK_LeftArrow), flags: .maskShift) }
            } else {
                Self.press(UInt16(kVK_LeftArrow), flags: [.maskCommand, .maskShift])   // select to the start of the line
            }
        }
        pasteboard.clearContents()
        let before = pasteboard.changeCount
        Self.press(UInt16(kVK_ANSI_C), flags: .maskCommand)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            guard pasteboard.changeCount != before, let text = pasteboard.string(forType: .string), !text.isEmpty else {
                Self.restore(saved, to: pasteboard); return
            }
            let output: String, lang: Lang, words: [String]
            if restoring, let previous, text == previous.fixed {
                (output, lang, words) = (previous.original, previous.originalLang, [])
            } else if restoring, let previous, previous.wasSelection {
                Self.press(UInt16(kVK_RightArrow), flags: [])   // the reselected text is not ours any more: leave it alone
                Self.restore(saved, to: pasteboard); return
            } else if hasSelection {
                // A selection (⌘A) is fixed word by word when the lists know the words, else converted whole.
                let perWord = converter.fixTail(text, isKnown: self.isKnown)
                if !perWord.fixedWords.isEmpty, self.isKnown("a", .en) != nil {
                    (output, lang, words) = (perWord.text, perWord.lang, perWord.fixedWords)
                } else {
                    let result = converter.fix(text)
                    (output, lang) = (result.text, result.lang)
                    words = result.text.split(whereSeparator: \.isWhitespace).map(String.init)
                }
            } else {
                let result = converter.fixTail(text, isKnown: self.isKnown)
                (output, lang, words) = (result.text, result.lang, result.fixedWords)
                if words.isEmpty {
                    Self.press(UInt16(kVK_RightArrow), flags: [])   // nothing to fix: drop the selection
                    Self.restore(saved, to: pasteboard); return
                }
            }
            pasteboard.clearContents()
            pasteboard.setString(output, forType: .string)
            Self.press(UInt16(kVK_ANSI_V), flags: .maskCommand)
            if !words.isEmpty {
                self.lastFix = LastFix(original: text, fixed: output, wasSelection: hasSelection,
                                       originalLang: lang == .ar ? .en : .ar, at: Date())
            }
            self.onFix(lang, words)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { Self.restore(saved, to: pasteboard) }
        }
    }

    private static func press(_ key: UInt16, flags: CGEventFlags) {
        let source = CGEventSource(stateID: .privateState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down)
            event?.flags = flags
            event?.setIntegerValueField(.eventSourceUserData, value: AutoFixer.eventTag)   // our own keys: the monitors ignore them
            event?.post(tap: .cghidEventTap)
        }
    }

    private static func snapshot(_ pasteboard: NSPasteboard) -> [[NSPasteboard.PasteboardType: Data]] {
        (pasteboard.pasteboardItems ?? []).map { item in
            Dictionary(uniqueKeysWithValues: item.types.compactMap { type in item.data(forType: type).map { (type, $0) } })
        }
    }

    private static func restore(_ saved: [[NSPasteboard.PasteboardType: Data]], to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        let items = saved.map { entry -> NSPasteboardItem in
            let item = NSPasteboardItem()
            for (type, data) in entry { item.setData(data, forType: type) }
            return item
        }
        if !items.isEmpty { pasteboard.writeObjects(items) }
    }
}
