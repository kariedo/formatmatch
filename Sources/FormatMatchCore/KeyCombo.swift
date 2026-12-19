import AppKit
import Carbon.HIToolbox

/// A global keyboard shortcut: one key plus modifiers.
public struct KeyCombo: Equatable, Sendable {
  public let keyCode: UInt16
  /// The character of the key without modifiers. Used for display only.
  public let key: String
  private let modifierBits: UInt

  public var modifiers: NSEvent.ModifierFlags { .init(rawValue: modifierBits) }

  private static let shortcutModifiers: NSEvent.ModifierFlags = [
    .command, .option, .control, .shift,
  ]

  private static let functionKeys: [Int: String] = [
    kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5",
    kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10",
    kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15",
    kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
  ]

  private static let namedKeys: [Int: String] = [
    kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫",
    kVK_ForwardDelete: "⌦", kVK_Escape: "⎋", kVK_Home: "↖", kVK_End: "↘",
    kVK_PageUp: "⇞", kVK_PageDown: "⇟", kVK_LeftArrow: "←", kVK_RightArrow: "→",
    kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_ANSI_KeypadEnter: "⌤",
  ]

  /// Returns nil for a key that would block normal typing: one without Command,
  /// Option or Control that is not a function key.
  public init?(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, key: String) {
    let relevant = modifiers.intersection(Self.shortcutModifiers)
    guard
      Self.functionKeys[Int(keyCode)] != nil
        || !relevant.isDisjoint(with: [.command, .option, .control])
    else { return nil }
    self.keyCode = keyCode
    self.key = key
    modifierBits = relevant.rawValue
  }

  public var displayText: String {
    var text = ""
    if modifiers.contains(.control) { text += "⌃" }
    if modifiers.contains(.option) { text += "⌥" }
    if modifiers.contains(.shift) { text += "⇧" }
    if modifiers.contains(.command) { text += "⌘" }
    let code = Int(keyCode)
    return text + (Self.functionKeys[code] ?? Self.namedKeys[code] ?? key.uppercased())
  }

  public var carbonModifiers: UInt32 {
    var result = 0
    if modifiers.contains(.command) { result |= cmdKey }
    if modifiers.contains(.option) { result |= optionKey }
    if modifiers.contains(.control) { result |= controlKey }
    if modifiers.contains(.shift) { result |= shiftKey }
    return UInt32(result)
  }

  // MARK: Storage in UserDefaults

  public var storedValue: [String: Any] {
    ["keyCode": Int(keyCode), "modifiers": Int(modifierBits), "key": key]
  }

  public init?(storedValue: [String: Any]) {
    guard
      let code = storedValue["keyCode"] as? Int, let keyCode = UInt16(exactly: code),
      let bits = storedValue["modifiers"] as? Int, let rawModifiers = UInt(exactly: bits),
      let key = storedValue["key"] as? String
    else { return nil }
    self.init(keyCode: keyCode, modifiers: .init(rawValue: rawModifiers), key: key)
  }
}
