import Carbon
import Foundation

/// Turns text typed in the wrong layout into the right one, key by key.
/// The map is read from the Mac's own layouts (UCKeyTranslate), so it always matches what the keys type.
nonisolated struct LayoutConverter: Sendable {
    private let toArabic: [String: String]
    private let toEnglish: [String: String]
    private static let arabicDigits: [String: String] = Dictionary(
        uniqueKeysWithValues: zip("٠١٢٣٤٥٦٧٨٩".map(String.init), "0123456789".map(String.init)))

    init?(englishLayoutID: String = InputSourceIDs.abc, arabicLayoutID: String = InputSourceIDs.arabic123) {
        guard let english = Self.keyMap(layoutID: englishLayoutID),
              let arabic = Self.keyMap(layoutID: arabicLayoutID) else { return nil }
        var toArabic: [String: String] = [:], toEnglish: [String: String] = [:]
        for (key, latin) in english {
            guard let arabicChar = arabic[key], arabicChar != latin else { continue }
            if toArabic[latin] == nil { toArabic[latin] = arabicChar }
            if toEnglish[arabicChar] == nil { toEnglish[arabicChar] = latin }
        }
        for (indic, western) in Self.arabicDigits { toEnglish[indic] = western }
        self.toArabic = toArabic
        self.toEnglish = toEnglish
    }

    /// Converts toward the language the text is NOT in, and returns that language.
    func fix(_ text: String) -> (text: String, lang: Lang) {
        let counts = ScriptDetector.letterCounts(text)
        let hasIndicDigits = text.contains { Self.arabicDigits[String($0)] != nil }
        let target: Lang = (counts.arabic > counts.latin || (counts.arabic == 0 && counts.latin == 0 && hasIndicDigits)) ? .en : .ar
        return (convert(text, using: target == .ar ? toArabic : toEnglish), target)
    }

    /// Fixes only the trailing run typed in the wrong layout and leaves the rest of the line as it is.
    /// The run's script comes from the last letter; it grows word by word to the left until a word holds a letter of
    /// the other script, or (when `isKnown` can tell) a word that is a real word as typed but whose conversion is not
    /// a word. The last word is always fixed. `isKnown(word, lang)` returns nil when it cannot tell.
    /// `text` is the whole line; `fixedWords` are the converted words (empty when nothing changed).
    func fixTail(_ line: String, isKnown: (String, Lang) -> Bool? = { _, _ in nil }) -> (text: String, lang: Lang, fixedWords: [String]) {
        func scriptOf(_ c: Character) -> Lang? {
            let counts = ScriptDetector.letterCounts(String(c))
            return counts.arabic > 0 ? .ar : counts.latin > 0 ? .en : nil
        }
        var tokens: [(text: String, space: Bool)] = []
        for ch in line {
            if let last = tokens.last, last.space == ch.isWhitespace { tokens[tokens.count - 1].text.append(ch) }
            else { tokens.append((String(ch), ch.isWhitespace)) }
        }
        // Whole line, word by word, when the word lists are loaded. Words that are clearly wrong (not a word in
        // what they show, a word in the other layout) set the line's language; then every word in the other script
        // is converted too, unless it is a real word there whose conversion is not (an English term like "otp").
        // "Rfg;l من يومين" → «قبلكم من يومين»; "Ug;l lh ;dt" → «علكم ما كيف».
        func stemOf(_ t: String, _ l: Lang) -> String { let s = AutoFixDetector.trimmed(t) ?? t; return l == .en ? s.lowercased() : s }
        var intent: Lang?
        for token in tokens where !token.space {
            guard let s = token.text.lazy.compactMap(scriptOf).first else { continue }
            let other: Lang = s == .en ? .ar : .en
            if isKnown(stemOf(token.text, s), s) != true, isKnown(stemOf(toArabicAware(token.text, to: other), other), other) == true {
                intent = other
            }
        }
        if let intent {
            var fixed: [String] = []
            let line = tokens.map { token -> String in
                guard !token.space, let s = token.text.lazy.compactMap(scriptOf).first, s != intent else { return token.text }
                let converted = toArabicAware(token.text, to: intent)
                if isKnown(stemOf(token.text, s), s) == true, isKnown(stemOf(converted, intent), intent) != true { return token.text }
                fixed.append(converted)
                return converted
            }
            return (line.joined(), intent, fixed)
        }
        guard let lastIndex = tokens.lastIndex(where: { !$0.space }), let source = line.reversed().lazy.compactMap(scriptOf).first else {
            return (line, .ar, [])
        }
        let target: Lang = source == .en ? .ar : .en
        let map = target == .ar ? toArabic : toEnglish
        var start = lastIndex
        var i = lastIndex
        while i >= 0 {
            let token = tokens[i]
            if token.space { i -= 1; continue }
            let counts = ScriptDetector.letterCounts(token.text)
            if (source == .en ? counts.arabic : counts.latin) > 0 { break }
            if i != lastIndex {
                let stem = AutoFixDetector.trimmed(token.text) ?? token.text
                let typed = source == .en ? stem.lowercased() : stem
                if isKnown(typed, source) == true {
                    let converted = toArabicAware(typed, to: target)
                    if isKnown(source == .en ? converted : converted.lowercased(), target) != true { break }
                }
            }
            start = i
            i -= 1
        }
        let prefix = tokens[..<start].map(\.text).joined()
        let tail = tokens[start...lastIndex].map(\.text).joined()
        let suffix = tokens[(lastIndex + 1)...].map(\.text).joined()
        let converted = toArabicAware(tail, to: target)
        let words = converted == tail ? [] : converted.split(whereSeparator: \.isWhitespace).map(String.init)
        return (prefix + converted + suffix, target, words)
    }

    /// Apps capitalise the first letter of a line ("lh" → "Lh"); a capital whose shifted Arabic key is not a letter
    /// (L → ٬) was meant lowercase. Capitals that type Arabic letters (H → أ) stay.
    func toArabicAware(_ text: String, to lang: Lang) -> String {
        guard lang == .ar else { return convert(text, using: toEnglish) }
        let cleaned = String(text.map { ch -> Character in
            guard ch.isUppercase, let shifted = toArabic[String(ch)],
                  ScriptDetector.letterCounts(shifted).arabic == 0 else { return ch }
            return Character(ch.lowercased())
        })
        return convert(cleaned, using: toArabic)
    }

    func convert(_ text: String, to lang: Lang) -> String {
        convert(text, using: lang == .ar ? toArabic : toEnglish)
    }

    /// Greedy: a key can type two letters (for example لا), so try two characters before one.
    private func convert(_ text: String, using map: [String: String]) -> String {
        let chars = Array(text)
        var out = "", i = 0
        while i < chars.count {
            if i + 1 < chars.count, let two = map[String(chars[i...i + 1])] {
                out += two; i += 2
            } else {
                out += map[String(chars[i])] ?? String(chars[i]); i += 1
            }
        }
        return out
    }

    /// Key (code + shift) → the text that layout types for it.
    static func keyMap(layoutID: String) -> [Int: String]? {
        guard let source = InputSourceIDs.find(layoutID),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        var map: [Int: String] = [:]
        data.withUnsafeBytes { buffer in
            guard let layout = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return }
            for code in 0..<51 where code != kVK_Tab && code != kVK_Space {
                for shift in [false, true] {
                    var dead: UInt32 = 0, length = 0
                    var chars = [UniChar](repeating: 0, count: 4)
                    let modifiers = UInt32(shift ? (shiftKey >> 8) & 0xFF : 0)
                    let status = UCKeyTranslate(layout, UInt16(code), UInt16(kUCKeyActionDown), modifiers,
                                                UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysBit),
                                                &dead, 4, &length, &chars)
                    guard status == noErr, length > 0 else { continue }
                    let text = String(utf16CodeUnits: chars, count: length)
                    if text.unicodeScalars.allSatisfy({ $0.value >= 0x20 && $0.value != 0x7F }) {
                        map[code * 2 + (shift ? 1 : 0)] = text
                    }
                }
            }
        }
        return map.isEmpty ? nil : map
    }
}
