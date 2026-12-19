import AppKit
import FormatMatchCore
import ServiceManagement

@MainActor
final class SettingsWindow: NSWindowController, NSWindowDelegate {
  private let defaults: UserDefaults
  private let onIconChange: () -> Void
  private let onShortcutChange: () -> Void
  private let onRecordingChange: (Bool) -> Void

  private let loginCheckbox = NSButton(
    checkboxWithTitle: "Start FormatMatch at login", target: nil, action: nil)
  private let hideIconCheckbox = NSButton(
    checkboxWithTitle: "Do not show the menu bar icon", target: nil, action: nil)
  private let shortcutCheckbox = NSButton(
    checkboxWithTitle: "Turn FormatMatch on or off with a shortcut:", target: nil, action: nil)
  private let recorder = ShortcutRecorder()
  private let shortcutError = SettingsWindow.makeNote("", color: .systemRed)
  private let accessNote = SettingsWindow.makeNote("")
  private let accessButton = NSButton(
    title: "Open Settings…", target: nil, action: nil)

  init(
    defaults: UserDefaults,
    onIconChange: @escaping () -> Void,
    onShortcutChange: @escaping () -> Void,
    onRecordingChange: @escaping (Bool) -> Void
  ) {
    self.defaults = defaults
    self.onIconChange = onIconChange
    self.onShortcutChange = onShortcutChange
    self.onRecordingChange = onRecordingChange
    let window = NSWindow(
      contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: true)
    window.title = "FormatMatch Settings"
    window.isReleasedWhenClosed = false
    super.init(window: window)
    window.delegate = self
    window.contentView = makeContent()
    connectControls()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func show() {
    refresh()
    if let window, !window.isVisible {
      window.setContentSize(window.contentView?.fittingSize ?? .zero)
      window.center()
    }
    NSApp.activate()
    showWindow(nil)
    window?.makeKeyAndOrderFront(nil)
  }

  func showShortcutError(_ message: String?) {
    shortcutError.stringValue = message ?? ""
    shortcutError.isHidden = message == nil
  }

  // The user can change these settings in System Settings while the window is open.
  func windowDidBecomeKey(_ notification: Notification) { refresh() }

  func windowDidResignKey(_ notification: Notification) { recorder.stopRecording() }

  func refresh() {
    let loginStatus = SMAppService.mainApp.status
    loginCheckbox.allowsMixedState = loginStatus == .requiresApproval
    loginCheckbox.state =
      switch loginStatus {
      case .enabled: .on
      case .requiresApproval: .mixed
      default: .off
      }
    hideIconCheckbox.state = defaults.bool(forKey: DefaultsKey.hideStatusIcon) ? .on : .off
    let shortcutEnabled = defaults.bool(forKey: DefaultsKey.shortcutEnabled)
    shortcutCheckbox.state = shortcutEnabled ? .on : .off
    recorder.isEnabled = shortcutEnabled
    recorder.combo = defaults.dictionary(forKey: DefaultsKey.shortcut)
      .flatMap(KeyCombo.init(storedValue:))

    let needsAttention = ClipboardAccess.needsAttention
    accessNote.stringValue =
      needsAttention
      ? "macOS limits clipboard access for FormatMatch. Allow it in Privacy & Security > "
        + "Paste from Other Apps."
      : "FormatMatch removes formatting from the text you copy, so it takes the format "
        + "of the document you paste it into."
    accessNote.textColor = needsAttention ? .systemRed : .secondaryLabelColor
    accessButton.isHidden = !needsAttention
  }

  // MARK: Actions

  private func connectControls() {
    for (button, action) in [
      (loginCheckbox, #selector(changeLogin)),
      (hideIconCheckbox, #selector(changeHideIcon)),
      (shortcutCheckbox, #selector(changeShortcutEnabled)),
      (accessButton, #selector(openClipboardSettings)),
    ] {
      button.target = self
      button.action = action
    }
    recorder.onRecordingChange = onRecordingChange
    recorder.onChange = { [weak self] combo in
      guard let self else { return }
      defaults.set(combo?.storedValue, forKey: DefaultsKey.shortcut)
      onShortcutChange()
    }
  }

  @objc private func changeLogin() {
    let service = SMAppService.mainApp
    do {
      switch service.status {
      case .enabled: try service.unregister()
      case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
      default: try service.register()
      }
    } catch {
      if let window { NSAlert(error: error).beginSheetModal(for: window) }
    }
    refresh()
  }

  @objc private func changeHideIcon() {
    defaults.set(hideIconCheckbox.state == .on, forKey: DefaultsKey.hideStatusIcon)
    onIconChange()
  }

  @objc private func changeShortcutEnabled() {
    defaults.set(shortcutCheckbox.state == .on, forKey: DefaultsKey.shortcutEnabled)
    recorder.stopRecording()
    onShortcutChange()
    refresh()
  }

  @objc private func openClipboardSettings() { ClipboardAccess.openSettings() }

  // MARK: Layout

  private func makeContent() -> NSView {
    let shortcutRow = NSStackView(views: [shortcutCheckbox, recorder])
    recorder.widthAnchor.constraint(greaterThanOrEqualToConstant: 130).isActive = true
    let hideIconNote = Self.makeNote(
      "To open this window without the icon, open FormatMatch again in Finder or Spotlight.")
    shortcutError.isHidden = true

    let stack = NSStackView(views: [
      loginCheckbox, hideIconCheckbox, hideIconNote, shortcutRow, shortcutError, accessNote,
      accessButton,
    ])
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 10
    stack.setCustomSpacing(3, after: hideIconCheckbox)
    stack.setCustomSpacing(18, after: shortcutRow)
    stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
    // With leading alignment the stack view does not keep the right margin for wide rows.
    for view in stack.arrangedSubviews {
      view.trailingAnchor.constraint(lessThanOrEqualTo: stack.trailingAnchor, constant: -20)
        .isActive = true
    }
    return stack
  }

  private static func makeNote(_ text: String, color: NSColor = .secondaryLabelColor)
    -> NSTextField
  {
    let note = NSTextField(wrappingLabelWithString: text)
    note.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
    note.textColor = color
    note.isSelectable = false
    note.preferredMaxLayoutWidth = 420
    return note
  }
}
