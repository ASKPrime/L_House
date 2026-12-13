import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  // Bouton rouge : la fenêtre se cache, l'app reste (icône de la barre des
  // menus) et disparaît du Dock jusqu'à sa réouverture.
  override func close() {
    orderOut(nil)
    NSApp.setActivationPolicy(.accessory)
  }

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    // Pas de barre de titre noire : le dégradé de l'app monte jusqu'en haut,
    // seuls les boutons rouge/orange/vert restent par-dessus.
    self.titlebarAppearsTransparent = true
    self.titleVisibility = .hidden
    self.styleMask.insert(.fullSizeContentView)
    self.appearance = NSAppearance(named: .darkAqua)
    self.backgroundColor = NSColor(red: 0x2C / 255.0, green: 0x2C / 255.0, blue: 0x30 / 255.0, alpha: 1)
    self.minSize = NSSize(width: 380, height: 600)
    // Taille par défaut 980 × 670, puis le Mac retient celle que tu choisis.
    self.setFrameAutosaveName("LHouseMain")

    RegisterGeneratedPlugins(registry: flutterViewController)

    // Raccourcis système (⌘Tab, ⌘Q, ⌘Espace…) pendant la prise en main.
    let keys = FlutterMethodChannel(
      name: "lhouse/keys",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    KeyCapture.shared.channel = keys
    keys.setMethodCallHandler { call, result in
      if call.method == "capture" {
        result(KeyCapture.shared.setCapture((call.arguments as? Bool) ?? false))
      } else {
        result(FlutterMethodNotImplemented)
      }
    }

    super.awakeFromNib()
  }
}

/// Intercepte les raccourcis avec ⌘ ou ⌃ (et ⌃ seule = touche Windows)
/// tant que L House est au premier plan et que la prise en main est active,
/// puis les transmet à l'app en codes Windows. Demande l'autorisation
/// « Accessibilité », déjà nécessaire à l'agent du Mac.
final class KeyCapture {
  static let shared = KeyCapture()
  var channel: FlutterMethodChannel?
  private var tap: CFMachPort?
  private var swallowed = Set<Int64>()
  private var controlAlone = false
  private var active = false

  func setCapture(_ on: Bool) -> Bool {
    active = on
    swallowed.removeAll()
    controlAlone = false
    if !on {
      if let t = tap { CGEvent.tapEnable(tap: t, enable: false) }
      return true
    }
    if let t = tap {
      CGEvent.tapEnable(tap: t, enable: true)
      return true
    }
    let mask =
      (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)
      | (1 << CGEventType.flagsChanged.rawValue)
    guard
      let t = CGEvent.tapCreate(
        tap: .cgSessionEventTap, place: .headInsertEventTap,
        options: .defaultTap, eventsOfInterest: CGEventMask(mask),
        callback: { _, type, event, _ in
          KeyCapture.shared.handle(type: type, event: event)
        }, userInfo: nil)
    else { return false }
    tap = t
    let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, t, 0)
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    CGEvent.tapEnable(tap: t, enable: true)
    return true
  }

  private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
    let pass = Unmanaged.passUnretained(event)
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
      if active, let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
      return pass
    }
    guard active, NSApp.isActive else { return pass }
    let code = event.getIntegerValueField(.keyboardEventKeycode)
    let flags = event.flags
    switch type {
    case .flagsChanged:
      if code == 59 || code == 62 {  // ⌃
        if flags.contains(.maskControl) {
          controlAlone = true
        } else if controlAlone {
          controlAlone = false
          send(vk: 0x5B, mods: [])  // ⌃ seule = touche Windows
        }
        return nil
      }
      controlAlone = false
    case .keyDown:
      controlAlone = false
      if flags.contains(.maskCommand) || flags.contains(.maskControl) {
        swallowed.insert(code)
        let vk = KeyCapture.windowsKey(event: event, code: code)
        if vk != 0 {
          var mods: [Int] = []
          if flags.contains(.maskShift) { mods.append(0x10) }
          if flags.contains(.maskCommand) { mods.append(0x11) }  // ⌘ = Ctrl
          if flags.contains(.maskAlternate) { mods.append(0x12) }
          if flags.contains(.maskControl) { mods.append(0x5B) }  // ⌃ = Windows
          send(vk: vk, mods: mods)
        }
        return nil
      }
    case .keyUp:
      if swallowed.remove(code) != nil { return nil }
    default:
      break
    }
    return pass
  }

  private func send(vk: Int, mods: [Int]) {
    channel?.invokeMethod("combo", arguments: ["vk": vk, "mods": mods])
  }

  /// Lettres selon la disposition du clavier (AZERTY compris), le reste
  /// selon la position de la touche.
  private static func windowsKey(event: CGEvent, code: Int64) -> Int {
    if let ch = NSEvent(cgEvent: event)?.charactersIgnoringModifiers?.uppercased(),
      ch.count == 1, let a = ch.unicodeScalars.first?.value, a >= 65, a <= 90
    {
      return Int(a)
    }
    let table: [Int64: Int] = [
      29: 0x30, 18: 0x31, 19: 0x32, 20: 0x33, 21: 0x34, 23: 0x35, 22: 0x36,
      26: 0x37, 28: 0x38, 25: 0x39,
      36: 0x0D, 48: 0x09, 49: 0x20, 51: 0x08, 53: 0x1B, 117: 0x2E,
      115: 0x24, 119: 0x23, 116: 0x21, 121: 0x22,
      123: 0x25, 124: 0x27, 125: 0x28, 126: 0x26,
      122: 0x70, 120: 0x71, 99: 0x72, 118: 0x73, 96: 0x74, 97: 0x75,
      98: 0x76, 100: 0x77, 101: 0x78, 109: 0x79, 103: 0x7A, 111: 0x7B,
    ]
    return table[code] ?? 0
  }
}
