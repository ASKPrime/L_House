import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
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

    super.awakeFromNib()
  }
}
