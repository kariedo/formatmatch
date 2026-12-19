import AppKit
import FormatMatchCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
  private let defaults = UserDefaults.standard
  private let watcher = ClipboardWatcher()
  private let hotKeys = HotKeyCenter()
  private var statusItem: NSStatusItem?
  private lazy var settingsWindow = SettingsWindow(
    defaults: defaults,
    onIconChange: { [weak self] in self?.updateStatusIcon() },
    onShortcutChange: { [weak self] in self?.updateShortcut() },
    onRecordingChange: { [weak self] isRecording in
      if isRecording { self?.hotKeys.unregister() } else { self?.updateShortcut() }
    })

  private let activeItem = NSMenuItem(
    title: "Active", action: #selector(toggleActive), keyEquivalent: "")
  private let accessItem = NSMenuItem(
    title: "Allow Clipboard Access…", action: #selector(openClipboardSettings), keyEquivalent: "")

  func applicationDidFinishLaunching(_ notification: Notification) {
    defaults.register(defaults: [DefaultsKey.isActive: true])
    updateStatusIcon()
    watcher.onCheck = { [weak self] in self?.updateAccessState() }
    watcher.isActive = defaults.bool(forKey: DefaultsKey.isActive)
    watcher.start()
    updateActiveState()
    hotKeys.onPress = { [weak self] in self?.toggleActive() }
    updateShortcut()
  }

  // With the icon hidden, opening the app again is the only way to reach Settings.
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
    if statusItem == nil { showSettings() }
    return false
  }

  // MARK: Active state

  @objc func toggleActive() {
    let isActive = !watcher.isActive
    defaults.set(isActive, forKey: DefaultsKey.isActive)
    watcher.isActive = isActive
    updateActiveState()
  }

  private func updateActiveState() {
    let isActive = watcher.isActive
    activeItem.state = isActive ? .on : .off
    let image = NSImage(
      systemSymbolName: isActive ? "doc.on.clipboard.fill" : "doc.on.clipboard",
      accessibilityDescription: isActive ? "FormatMatch, active" : "FormatMatch, inactive")
    image?.isTemplate = true
    statusItem?.button?.image = image
    statusItem?.button?.appearsDisabled = !isActive
  }

  // MARK: Shortcut

  private func updateShortcut() {
    let combo =
      defaults.bool(forKey: DefaultsKey.shortcutEnabled)
      ? defaults.dictionary(forKey: DefaultsKey.shortcut).flatMap(KeyCombo.init(storedValue:))
      : nil
    var registered = combo
    do {
      try hotKeys.register(combo)
      settingsWindow.showShortcutError(nil)
    } catch {
      registered = nil
      settingsWindow.showShortcutError(error.message)
    }
    activeItem.keyEquivalent = registered?.key ?? ""
    activeItem.keyEquivalentModifierMask = registered?.modifiers ?? []
  }

  // MARK: Clipboard access

  private func updateAccessState() {
    accessItem.isHidden = !ClipboardAccess.needsAttention
  }

  @objc func openClipboardSettings() {
    ClipboardAccess.openSettings()
  }

  // MARK: Menu bar icon

  private func updateStatusIcon() {
    if defaults.bool(forKey: DefaultsKey.hideStatusIcon) {
      if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
      statusItem = nil
    } else if statusItem == nil {
      let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
      item.menu = makeMenu()
      statusItem = item
      updateActiveState()
    }
  }

  private func makeMenu() -> NSMenu {
    let menu = NSMenu()
    menu.delegate = self
    for item in [activeItem, accessItem] {
      item.menu?.removeItem(item)
      item.target = self
      menu.addItem(item)
    }
    menu.addItem(.separator())
    menu.addItem(
      withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ","
    ).target = self
    menu.addItem(
      withTitle: "About FormatMatch", action: #selector(showAbout), keyEquivalent: ""
    ).target = self
    menu.addItem(
      withTitle: "Quit FormatMatch", action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q")
    return menu
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    updateAccessState()
  }

  @objc private func showSettings() {
    settingsWindow.show()
  }

  @objc private func showAbout() {
    NSApp.activate()
    NSApp.orderFrontStandardAboutPanel(nil)
  }
}
