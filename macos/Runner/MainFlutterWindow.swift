import Cocoa
import Security
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    #if DEBUG
    if let slot = ProcessInfo.processInfo.environment["SIG_CHAT_DEMO"], ["A","B"].contains(slot) {
      title = slot == "A" ? "SIG 실시간 A · 상우 (0002)" : "SIG 실시간 B · 시은 (0003)"
      if let screen = NSScreen.main {
        let area = screen.visibleFrame
        let w = area.width / 2
        setFrame(NSRect(x: area.minX + (slot == "A" ? 0 : w), y: area.minY, width: w, height: area.height), display: true)
      }
    }
    FlutterMethodChannel(name: "sig/mock-session", binaryMessenger: flutterViewController.engine.binaryMessenger)
      .setMethodCallHandler { call, result in
        var query: [String: Any] = [
          kSecClass as String: kSecClassGenericPassword,
          kSecAttrService as String: "sig.local.mock.8081",
          kSecAttrAccount as String: "accessToken"
        ]
        let status: OSStatus
        switch call.method {
        case "read":
          query[kSecReturnData as String] = true
          var item: CFTypeRef?
          status = SecItemCopyMatching(query as CFDictionary, &item)
          if status == errSecItemNotFound { result(nil); return }
          if status == errSecSuccess, let data = item as? Data {
            result(String(data: data, encoding: .utf8)); return
          }
        case "write":
          guard let token = call.arguments as? String else {
            result(FlutterError(code: "argument", message: nil, details: nil)); return
          }
          let values = [kSecValueData as String: Data(token.utf8)]
          let update = SecItemUpdate(query as CFDictionary, values as CFDictionary)
          if update == errSecItemNotFound {
            query[kSecValueData as String] = Data(token.utf8)
            status = SecItemAdd(query as CFDictionary, nil)
          } else { status = update }
        case "delete":
          status = SecItemDelete(query as CFDictionary)
          if status == errSecItemNotFound { result(nil); return }
        default: result(FlutterMethodNotImplemented); return
        }
        if status == errSecSuccess { result(nil) }
        else { result(FlutterError(code: "keychain", message: nil, details: Int(status))) }
      }
    #endif

    super.awakeFromNib()
  }
}
