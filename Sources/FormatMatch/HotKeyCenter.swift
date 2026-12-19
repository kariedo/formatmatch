import Carbon.HIToolbox
import FormatMatchCore

/// Owns the one global shortcut. Carbon hot keys need no Accessibility permission.
@MainActor
final class HotKeyCenter {
  enum RegistrationError: Error, Equatable {
    case alreadyInUse
    case system(OSStatus)

    var message: String {
      switch self {
      case .alreadyInUse: "Another app already uses this shortcut."
      case .system(let status): "macOS rejected this shortcut (error \(status))."
      }
    }
  }

  private static let signature: OSType = 0x464D_5443  // "FMTC"

  var onPress: () -> Void = {}

  private var hotKey: EventHotKeyRef?
  private var handler: EventHandlerRef?

  /// Replaces the current shortcut. Nil removes it.
  func register(_ combo: KeyCombo?) throws(RegistrationError) {
    unregister()
    guard let combo else { return }
    try installHandler()

    // Exclusive mode: without it macOS reports no error when two apps share a shortcut.
    let status = RegisterEventHotKey(
      UInt32(combo.keyCode), combo.carbonModifiers,
      EventHotKeyID(signature: Self.signature, id: 1),
      GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &hotKey)
    guard status == noErr else {
      hotKey = nil
      throw status == OSStatus(eventHotKeyExistsErr) ? .alreadyInUse : .system(status)
    }
  }

  func unregister() {
    if let hotKey { UnregisterEventHotKey(hotKey) }
    hotKey = nil
  }

  private func installHandler() throws(RegistrationError) {
    guard handler == nil else { return }
    var eventType = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    // The app delegate keeps this object until the process ends, so the unretained
    // pointer stays valid. Carbon calls the handler on the main thread.
    let status = InstallEventHandler(
      GetApplicationEventTarget(),
      { _, _, context in
        guard let context else { return OSStatus(eventNotHandledErr) }
        let address = UInt(bitPattern: context)
        MainActor.assumeIsolated {
          guard let pointer = UnsafeRawPointer(bitPattern: address) else { return }
          Unmanaged<HotKeyCenter>.fromOpaque(pointer).takeUnretainedValue().onPress()
        }
        return noErr
      },
      1, &eventType, Unmanaged.passUnretained(self).toOpaque(), &handler)
    guard status == noErr else { throw .system(status) }
  }
}
