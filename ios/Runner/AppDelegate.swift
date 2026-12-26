import Contacts
import Flutter
import UIKit
import UserNotifications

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
    #if DEBUG
    FlutterMethodChannel(name: "sig/mock-session", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        let key = "sig.mock.session.v02"
        switch call.method {
        case "read": result(UserDefaults.standard.string(forKey: key))
        case "write":
          UserDefaults.standard.set(call.arguments as? String, forKey: key)
          result(nil)
        case "pushStatus":
          UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async { result(settings.authorizationStatus == .authorized) }
          }
        case "push":
          UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async { result(granted) }
          }
        default: result(FlutterMethodNotImplemented)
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
