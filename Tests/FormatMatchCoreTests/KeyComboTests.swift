import AppKit
import Carbon.HIToolbox
import Testing

@testable import FormatMatchCore

@Suite struct KeyComboTests {
  private let controlD = KeyCombo(keyCode: UInt16(kVK_ANSI_D), modifiers: [.control], key: "d")

  @Test func displaysModifiersInMacOrder() {
    let combo = KeyCombo(
      keyCode: UInt16(kVK_ANSI_D), modifiers: [.command, .shift, .option, .control], key: "d")

    #expect(combo?.displayText == "⌃⌥⇧⌘D")
  }

  @Test func displaysFunctionKeyByName() {
    let combo = KeyCombo(keyCode: UInt16(kVK_F5), modifiers: [], key: "\u{F708}")

    #expect(combo?.displayText == "F5")
  }

  @Test(arguments: [NSEvent.ModifierFlags(), .shift, .capsLock])
  func rejectsKeysNeededForTyping(modifiers: NSEvent.ModifierFlags) {
    #expect(KeyCombo(keyCode: UInt16(kVK_ANSI_D), modifiers: modifiers, key: "d") == nil)
  }

  @Test func ignoresModifiersThatAreNotPartOfAShortcut() {
    let combo = KeyCombo(
      keyCode: UInt16(kVK_ANSI_D), modifiers: [.control, .capsLock, .function], key: "d")

    #expect(combo == controlD)
  }

  @Test func convertsToCarbonModifiers() {
    let combo = KeyCombo(
      keyCode: UInt16(kVK_ANSI_D), modifiers: [.command, .shift, .option, .control], key: "d")

    #expect(combo?.carbonModifiers == UInt32(cmdKey | shiftKey | optionKey | controlKey))
  }

  @Test func survivesStorage() throws {
    let combo = try #require(controlD)

    #expect(KeyCombo(storedValue: combo.storedValue) == combo)
  }

  @Test func rejectsDamagedStorage() {
    #expect(KeyCombo(storedValue: ["keyCode": "x"]) == nil)
    #expect(KeyCombo(storedValue: ["keyCode": 99999, "modifiers": 0, "key": "d"]) == nil)
  }
}
