import AppKit
import Carbon.HIToolbox
import FormatMatchCore

/// A button that records the next key combination after a click.
/// Escape cancels. Delete removes the shortcut.
@MainActor
final class ShortcutRecorder: NSButton {
  var combo: KeyCombo? { didSet { updateTitle() } }
  var onChange: (KeyCombo?) -> Void = { _ in }
  /// The owner turns the global shortcut off while recording, so that pressing the
  /// current shortcut records it instead of running it.
  var onRecordingChange: (Bool) -> Void = { _ in }

  private var isRecording = false {
    didSet {
      guard isRecording != oldValue else { return }
      updateTitle()
      onRecordingChange(isRecording)
    }
  }

  init() {
    super.init(frame: .zero)
    bezelStyle = .rounded
    setButtonType(.momentaryPushIn)
    target = self
    action = #selector(startRecording)
    setAccessibilityLabel("Shortcut")
    updateTitle()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  override var acceptsFirstResponder: Bool { true }

  @objc private func startRecording() {
    isRecording = window?.makeFirstResponder(self) ?? false
  }

  func stopRecording() {
    isRecording = false
  }

  override func resignFirstResponder() -> Bool {
    stopRecording()
    return super.resignFirstResponder()
  }

  override func keyDown(with event: NSEvent) {
    if !record(event) { super.keyDown(with: event) }
  }

  // Command combinations arrive here and not in keyDown.
  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    record(event) || super.performKeyEquivalent(with: event)
  }

  private func record(_ event: NSEvent) -> Bool {
    guard isRecording, event.type == .keyDown else { return false }
    let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
    if modifiers.isEmpty, Int(event.keyCode) == kVK_Escape {
      stopRecording()
      return true
    }
    if modifiers.isEmpty, Int(event.keyCode) == kVK_Delete {
      finish(with: nil)
      return true
    }
    let key = event.characters(byApplyingModifiers: []) ?? ""
    guard let newCombo = KeyCombo(keyCode: event.keyCode, modifiers: modifiers, key: key) else {
      NSSound.beep()
      return true
    }
    finish(with: newCombo)
    return true
  }

  private func finish(with newCombo: KeyCombo?) {
    combo = newCombo
    stopRecording()
    onChange(newCombo)
  }

  private func updateTitle() {
    title = isRecording ? "Type shortcut…" : combo?.displayText ?? "Click to record"
  }
}
