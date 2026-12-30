import Foundation

/// A key pressed with modifiers: the key by its hardware key code, which is the same on every
/// keyboard layout, and the modifiers held with it. `character` is what the key typed when it was
/// recorded, kept only to write the combination out ("⌃⌥P").
struct KeyCombo: Hashable, Sendable {
    struct Modifiers: OptionSet, Hashable, Sendable {
        let rawValue: UInt32
        init(rawValue: UInt32) { self.rawValue = rawValue }

        static let control = Modifiers(rawValue: 1 << 0)
        static let option = Modifiers(rawValue: 1 << 1)
        static let shift = Modifiers(rawValue: 1 << 2)
        static let command = Modifiers(rawValue: 1 << 3)

        /// All four at once: what the Hyper key holds.
        static let hyper: Modifiers = [.control, .option, .shift, .command]
    }

    var keyCode: UInt16
    var modifiers: Modifiers
    var character: String?

    init(keyCode: UInt16, modifiers: Modifiers, character: String? = nil) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.character = character
    }

    /// The same keys are the same combination, whatever they typed when recorded.
    static func == (lhs: KeyCombo, rhs: KeyCombo) -> Bool {
        lhs.keyCode == rhs.keyCode && lhs.modifiers == rhs.modifiers
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(keyCode)
        hasher.combine(modifiers)
    }

    /// Whether it can be a trigger: it needs ⌘, ⌃ or ⌥, or a function key, so it never eats what you type.
    var isUsableAsTrigger: Bool {
        !modifiers.isDisjoint(with: [.command, .control, .option]) || Self.functionKeys.contains(keyCode)
    }

    /// The combination as macOS menus write it: ⌃⌥⇧⌘, then the key. All four read "Hyper".
    var displayName: String {
        if let tap = tappedModifier { return tap.symbol }
        if modifiers == .hyper { return "Hyper " + keyName }
        let symbols: [(Modifiers, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        return symbols.filter { modifiers.contains($0.0) }.map(\.1).joined() + keyName
    }

    /// The key alone: its symbol or name for keys that type nothing, else what it typed.
    var keyName: String {
        if let name = Self.specialKeyNames[keyCode] { return name }
        if let character, !character.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return character.uppercased()
        }
        if let name = Self.usLetters[keyCode] { return name }
        return "Key \(keyCode)"
    }

    /// Keys that type nothing visible, by key code (the US-layout hardware codes macOS uses on every layout).
    static let specialKeyNames = KeyText.symbolNames

    /// What the letter and digit keys type on a US layout, for combinations saved without a character.
    static let usLetters = KeyText.usLetters

    static let functionKeys = KeyText.functionKeys

    /// Key codes used by name elsewhere.
    enum Code {
        static let p: UInt16 = 35
        static let space: UInt16 = 49
        static let tab: UInt16 = 48
        static let escape: UInt16 = 53
        static let f18: UInt16 = 79
        static let capsLock: UInt16 = 57
        static let leftCommand: UInt16 = 55
        static let rightCommand: UInt16 = 54
        static let leftControl: UInt16 = 59
        static let rightControl: UInt16 = 62
        static let leftOption: UInt16 = 58
        static let rightOption: UInt16 = 61
    }
}
