import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var flutterChannel: FlutterMethodChannel?
  private var searchField: NSSearchField?
  private var moduleSegmentedControl: NSSegmentedControl?
  private var currentModuleIndex: Int = 0

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    // Make Flutter view fill the whole window, including title‑bar area.
    if let contentView = self.contentView {
      flutterViewController.view.frame = contentView.bounds
      flutterViewController.view.autoresizingMask = [.width, .height]
    }
    self.setFrame(windowFrame, display: true)


    RegisterGeneratedPlugins(registry: flutterViewController)

    // Configuration macOS native pour une expérience premium
    self.titlebarAppearsTransparent = true
    self.titleVisibility = .hidden
    self.styleMask.insert(.fullSizeContentView)
    self.isMovableByWindowBackground = true
    self.minSize = NSSize(width: 1000, height: 650)
    self.setContentSize(NSSize(width: 1440, height: 900))
    self.center()

    // NOTE: La NSToolbar native a été retirée pour une UI immersive.

    // Récupérer le canal pour communiquer avec Flutter
    if let controller = self.contentViewController as? FlutterViewController {
      flutterChannel = FlutterMethodChannel(name: "tena/macos", binaryMessenger: controller.engine.binaryMessenger)
    }

    // Restaurer la position/taille si disponible
    if let frameData = UserDefaults.standard.data(forKey: "TenaWindowFrame"),
       let frame = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSValue.self, from: frameData) {
      self.setFrame(frame.rectValue, display: true)
    }

    // Sauvegarder la frame à la fermeture
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(saveWindowFrame),
      name: NSWindow.willCloseNotification,
      object: self
    )

    // Écouter les changements de module depuis Flutter
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(moduleChanged(_:)),
      name: Notification.Name("TenaModuleChanged"),
      object: nil
    )

    super.awakeFromNib()
  }

  @objc private func moduleChanged(_ notification: Notification) {
    if let userInfo = notification.userInfo,
       let index = userInfo["index"] as? Int {
      currentModuleIndex = index
      updateModuleSegmentedControl()
    }
  }

  private func updateModuleSegmentedControl() {
    moduleSegmentedControl?.selectedSegment = currentModuleIndex
  }

  @objc private func saveWindowFrame() {
    let frameData = try? NSKeyedArchiver.archivedData(withRootObject: NSValue(rect: self.frame), requiringSecureCoding: false)
    UserDefaults.standard.set(frameData, forKey: "TenaWindowFrame")
  }

  // Permet le redimensionnement fluide
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { true }

  // MARK: - Toolbar Actions (maintained for compatibility, but no native toolbar is present)

  @objc private func searchAction(_ sender: NSSearchField) {
    let query = sender.stringValue
    flutterChannel?.invokeMethod("search", arguments: ["query": query])
  }

  @objc private func newTransactionAction(_ sender: Any) {
    flutterChannel?.invokeMethod("new_transaction", arguments: nil)
  }

  @objc private func importAction(_ sender: Any) {
    flutterChannel?.invokeMethod("import_csv", arguments: nil)
  }

  @objc private func exportAction(_ sender: Any) {
    flutterChannel?.invokeMethod("export_csv", arguments: nil)
  }

  @objc private func showBackupsAction(_ sender: Any) {
    flutterChannel?.invokeMethod("navigate", arguments: ["index": 15])
  }

  @objc private func showRestoreAction(_ sender: Any) {
    flutterChannel?.invokeMethod("restore_backup", arguments: nil)
  }

  @objc private func moduleSelected(_ sender: NSSegmentedControl) {
    let index = sender.selectedSegment
    currentModuleIndex = index
    flutterChannel?.invokeMethod("navigate", arguments: ["index": index])
  }

  @objc private func toggleSidebarAction(_ sender: Any) {
    flutterChannel?.invokeMethod("toggle_sidebar", arguments: nil)
  }

  @objc private func syncAction(_ sender: Any) {
    flutterChannel?.invokeMethod("sync", arguments: nil)
  }
}

// MARK: - Touch Bar Support

extension MainFlutterWindow {
  override func makeTouchBar() -> NSTouchBar? {
    let touchBar = NSTouchBar()
    touchBar.delegate = self
    touchBar.customizationIdentifier = NSTouchBar.CustomizationIdentifier("TenaTouchBar")
    touchBar.defaultItemIdentifiers = [
      NSTouchBarItem.Identifier("TenaTouchBarNewTransaction"),
      NSTouchBarItem.Identifier("TenaTouchBarSearch"),
      NSTouchBarItem.Identifier.flexibleSpace,
      NSTouchBarItem.Identifier("TenaTouchBarModuleSelector"),
    ]
    return touchBar
  }
}

extension MainFlutterWindow: NSTouchBarDelegate {
  func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
    switch identifier {
    case NSTouchBarItem.Identifier("TenaTouchBarNewTransaction"):
      let item = NSCustomTouchBarItem(identifier: identifier)
      let button = NSButton(title: "Nouvelle transaction", target: self, action: #selector(newTransactionAction(_:)))
      button.bezelStyle = .rounded
      button.image = NSImage(systemSymbolName: "plus.circle.fill", accessibilityDescription: "Nouvelle transaction")
      button.imagePosition = .imageLeading
      button.font = NSFont.systemFont(ofSize: 14, weight: .semibold)
      item.view = button
      return item

    case NSTouchBarItem.Identifier("TenaTouchBarSearch"):
      let item = NSCustomTouchBarItem(identifier: identifier)
      let searchField = NSSearchField(frame: NSRect(x: 0, y: 0, width: 200, height: 30))
      searchField.placeholderString = "Rechercher…"
      searchField.action = #selector(searchAction(_:))
      searchField.target = self
      searchField.sendsWholeSearchString = true
      item.view = searchField
      return item

    case NSTouchBarItem.Identifier("TenaTouchBarModuleSelector"):
      let item = NSCustomTouchBarItem(identifier: identifier)
      let modules = ["Accueil", "Budget", "Trans.", "Catég.", "Objectifs", "Prévis.", "Patr.", "IA"]
      let segmentedControl = NSSegmentedControl(labels: modules, trackingMode: .selectOne, target: self, action: #selector(moduleSelected(_:)))
      segmentedControl.selectedSegment = currentModuleIndex
      segmentedControl.segmentStyle = .automatic
      segmentedControl.frame = NSRect(x: 0, y: 0, width: modules.count * 60, height: 30)
      item.view = segmentedControl
      return item

    default:
      return nil
    }
  }
}
