import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    OpenedFiles.shared.receive(connectionOptions.urlContexts)
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    OpenedFiles.shared.receive(URLContexts)
  }
}

/// « Ouvrir avec KALIX » : copie le relevé puis le remet à l'application,
/// même canal que sur macOS et Android.
final class OpenedFiles {
  static let shared = OpenedFiles()

  private var channel: FlutterMethodChannel?
  private var pending: [String] = []
  private var dartReady = false

  func attach(_ messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "tena/macos", binaryMessenger: messenger)
    channel?.setMethodCallHandler { [weak self] call, result in
      guard call.method == "ready", let self = self else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.dartReady = true
      result(self.pending)
      self.pending = []
    }
  }

  func receive(_ contexts: Set<UIOpenURLContext>) {
    guard let url = contexts.first?.url, url.isFileURL else { return }
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ouverture")
    try? FileManager.default.removeItem(at: dir)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let target = dir.appendingPathComponent(url.lastPathComponent)
    guard (try? FileManager.default.copyItem(at: url, to: target)) != nil else { return }
    if dartReady {
      channel?.invokeMethod("open_file", arguments: ["path": target.path])
    } else {
      pending = [target.path]
    }
  }
}
