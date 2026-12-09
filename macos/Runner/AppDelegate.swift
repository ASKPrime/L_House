import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  // L'agent du Mac vit dans l'app : il s'arrête quand on la ferme.
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
