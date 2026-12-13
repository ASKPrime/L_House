import Cocoa
import FlutterMacOS
import ServiceManagement

@main
class AppDelegate: FlutterAppDelegate {
  private var statusItem: NSStatusItem?

  // Application d'arrière-plan : fermer la fenêtre la cache seulement.
  // L House (et l'agent du Mac) continuent, avec une icône dans la barre des
  // menus ; ⌘Q ou « Quitter » l'arrêtent vraiment.
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  override func applicationDidFinishLaunching(_ notification: Notification) {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    if let button = item.button {
      button.image = NSImage(systemSymbolName: "house.fill", accessibilityDescription: "L House")
      button.image?.isTemplate = true
    }
    let menu = NSMenu()
    menu.addItem(withTitle: "Ouvrir L House", action: #selector(showMain), keyEquivalent: "")
    menu.addItem(NSMenuItem.separator())
    menu.addItem(withTitle: "Quitter L House", action: #selector(quit), keyEquivalent: "")
    for i in menu.items { i.target = self }
    item.menu = menu
    statusItem = item

    // Démarrage avec le Mac (macOS 13 et plus).
    if #available(macOS 13.0, *) {
      try? SMAppService.mainApp.register()
    }
  }

  // Clic sur l'icône du Dock alors que la fenêtre est cachée.
  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    if !flag { showMain() }
    return true
  }

  @objc func showMain() {
    NSApp.setActivationPolicy(.regular)
    mainFlutterWindow?.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  @objc func quit() {
    NSApp.terminate(nil)
  }
}
