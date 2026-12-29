import Contacts
import Flutter
import UIKit
import Security

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PhoneContacts") else { return }
    #if SIG_DEVELOPMENT
    FlutterMethodChannel(name: "sig/mock-session", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        var query: [String: Any] = [
          kSecClass as String: kSecClassGenericPassword,
          kSecAttrService as String: "sig.mock.session",
          kSecAttrAccount as String: "accessToken"
        ]
        var status: OSStatus
        switch call.method {
        case "read":
          query[kSecReturnData as String] = true
          var item: CFTypeRef?
          status = SecItemCopyMatching(query as CFDictionary, &item)
          if status == errSecSuccess, let bytes = item as? Data {
            result(String(data: bytes, encoding: .utf8))
            return
          }
        case "delete":
          status = SecItemDelete(query as CFDictionary)
        case "write":
          guard let token = call.arguments as? String else {
            result(FlutterError(code: "token", message: "Missing token", details: nil))
            return
          }
          let values: [String: Any] = [
            kSecValueData as String: Data(token.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
          ]
          status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
          if status == errSecItemNotFound {
            query.merge(values) { _, new in new }
            status = SecItemAdd(query as CFDictionary, nil)
          }
        default: result(FlutterMethodNotImplemented); return
        }
        if status == errSecSuccess || (status == errSecItemNotFound && call.method != "write") {
          result(nil)
        } else {
          result(FlutterError(code: "keychain", message: "Keychain error", details: status))
        }
      }
    #endif
    FlutterMethodChannel(name: "sig/contacts", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        switch call.method {
        case "load": Self.loadContacts(result)
        case "settings":
          UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) { result($0) }
        default: result(FlutterMethodNotImplemented)
        }
      }
  }

  private static func loadContacts(_ result: @escaping FlutterResult) {
    let store = CNContactStore()
    let status = CNContactStore.authorizationStatus(for: .contacts)
    if status == .notDetermined {
      store.requestAccess(for: .contacts) { _, error in
        DispatchQueue.main.async {
          if CNContactStore.authorizationStatus(for: .contacts) == .notDetermined {
            result(FlutterError(code: "request", message: error?.localizedDescription, details: nil))
          } else {
            loadContacts(result)
          }
        }
      }
      return
    }
    var limited = false
    if #available(iOS 18.0, *) { limited = status == .limited }
    guard status == .authorized || limited else {
      result(FlutterError(code: status == .restricted ? "restricted" : "denied", message: nil, details: nil))
      return
    }
    let isLimited = limited
    DispatchQueue.global(qos: .userInitiated).async {
      let request = CNContactFetchRequest(keysToFetch: [
        CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
        CNContactPhoneNumbersKey as CNKeyDescriptor
      ])
      request.sortOrder = .userDefault
      var rows = [[String: String]]()
      var seen = Set<String>()
      do {
        try store.enumerateContacts(with: request) { contact, _ in
          let name = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
          for number in contact.phoneNumbers {
            let phone = number.value.stringValue
            let digits = phone.filter { $0.isNumber }
            guard !digits.isEmpty, seen.insert(digits).inserted else { continue }
            rows.append(["name": name.isEmpty ? "이름 없음" : name, "phone": phone])
          }
        }
        let payload: [String: Any] = ["limited": isLimited, "contacts": rows]
        DispatchQueue.main.async { result(payload) }
      } catch {
        DispatchQueue.main.async { result(FlutterError(code: "read", message: nil, details: nil)) }
      }
    }
  }
}
