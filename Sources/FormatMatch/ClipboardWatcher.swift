import AppKit
import FormatMatchCore

/// Polls the clipboard, because macOS sends no notification when it changes.
@MainActor
final class ClipboardWatcher {
  private static let interval: TimeInterval = 0.75

  private let pasteboard = NSPasteboard.general
  private var lastChangeCount = 0
  private var timer: Timer?

  /// While this is false the counter is not updated, so text copied during that time
  /// is cleaned as soon as the app is active again.
  var isActive = false

  /// Runs after each check that looked at a new copy.
  var onCheck: () -> Void = {}

  func start() {
    let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.check() }
    }
    timer.tolerance = 0.1
    // Common modes keep the timer running while a menu is open.
    RunLoop.main.add(timer, forMode: .common)
    self.timer = timer
  }

  private func check() {
    guard isActive, pasteboard.changeCount != lastChangeCount else { return }
    // Set before the read: a denied read must not cause a new alert on every poll.
    lastChangeCount = pasteboard.changeCount
    if let snapshot = ClipboardCleaner.plainText(in: pasteboard),
      ClipboardCleaner.write(snapshot, to: pasteboard)
    {
      lastChangeCount = pasteboard.changeCount
    }
    onCheck()
  }
}
