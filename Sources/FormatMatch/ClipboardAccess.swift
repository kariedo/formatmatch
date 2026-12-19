import AppKit

/// The macOS privacy setting that controls clipboard reads by this app.
@MainActor
enum ClipboardAccess {
  /// True after macOS has shown its alert and before the user chose Always Allow.
  /// Before the first alert the state is `.default`, and the app is not in the list yet.
  static var needsAttention: Bool {
    switch NSPasteboard.general.accessBehavior {
    case .ask, .alwaysDeny: true
    case .default, .alwaysAllow: false
    @unknown default: false
    }
  }

  static func openSettings() {
    let pane =
      "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Pasteboard"
    if let url = URL(string: pane) { NSWorkspace.shared.open(url) }
  }
}
