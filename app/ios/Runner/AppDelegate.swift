import Flutter
import UIKit
import UserNotifications
import Vision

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
    OpenedFiles.shared.attach(engineBridge.applicationRegistrar.messenger())
    let channel = FlutterMethodChannel(
      name: "kalix/systeme", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "share":
        let args = call.arguments as? [String: Any]
        result(self?.share(args?["name"] as? String, args?["content"] as? String) ?? false)
      case "readText":
        guard let data = (call.arguments as? FlutterStandardTypedData)?.data else {
          return result("")
        }
        DispatchQueue.global(qos: .userInitiated).async {
          let request = VNRecognizeTextRequest()
          request.recognitionLanguages = ["fr-FR", "en-US"]
          try? VNImageRequestHandler(data: data, options: [:]).perform([request])
          let text = (request.results ?? [])
            .compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
          DispatchQueue.main.async { result(text) }
        }
      case "askNotifications":
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in
          DispatchQueue.main.async { result(ok) }
        }
      case "notify":
        let title = (call.arguments as? [String: Any])?["title"] as? String ?? ""
        let content = UNMutableNotificationContent()
        content.title = "KALIX"
        content.body = title
        UNUserNotificationCenter.current().add(
          UNNotificationRequest(identifier: title, content: content, trigger: nil))
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func share(_ name: String?, _ content: String?) -> Bool {
    guard let name = name, let content = content else { return false }
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("partage")
    try? FileManager.default.removeItem(at: dir)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let file = dir.appendingPathComponent((name as NSString).lastPathComponent)
    guard (try? content.write(to: file, atomically: true, encoding: .utf8)) != nil,
      let window = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene }).flatMap({ $0.windows })
        .first(where: { $0.isKeyWindow }),
      var top = window.rootViewController
    else { return false }
    while let next = top.presentedViewController { top = next }
    let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
    sheet.popoverPresentationController?.sourceView = top.view
    sheet.popoverPresentationController?.sourceRect = CGRect(
      x: top.view.bounds.midX, y: top.view.bounds.midY, width: 1, height: 1)
    top.present(sheet, animated: true)
    return true
  }
}
