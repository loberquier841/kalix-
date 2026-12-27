import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private var flutterChannel: FlutterMethodChannel?
  private var statusItem: NSStatusItem?
  private var dockMenu: NSMenu?
  /// Fichiers demandés avant que Flutter soit prêt (app lancée par un fichier).
  private var pendingFiles: [String] = []
  private var dartReady = false

  override func applicationDidFinishLaunching(_ notification: Notification) {
    // Pas d'appel à super : FlutterAppDelegate n'implémente pas cette méthode,
    // l'appeler levait une exception et tout ce qui suit était sauté
    // (menus, Dock, canal avec Flutter).

    // Configurer le menu natif macOS
    setupMacOSMenuBar()

    // Configurer le menu du Dock
    setupDockMenu()

    // Configurer l'icône de la barre de menus (optionnelle)
    setupStatusItem()

    // Récupérer le canal pour communiquer avec Flutter
    if let window = NSApplication.shared.windows.first,
       let controller = window.contentViewController as? FlutterViewController {
      flutterChannel = FlutterMethodChannel(name: "tena/macos", binaryMessenger: controller.engine.binaryMessenger)
    }
    flutterChannel?.setMethodCallHandler { [weak self] call, result in
      guard call.method == "ready", let self = self else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.dartReady = true
      result(self.pendingFiles)
      self.pendingFiles = []
    }

    // Observer les notifications de changement de fenêtre
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(windowDidBecomeKey(_:)),
      name: NSWindow.didBecomeKeyNotification,
      object: nil
    )
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  /// Fichiers ouverts depuis le Finder ou déposés sur l'icône. FlutterAppDelegate
  /// implémente `open urls:`, qui prend le pas sur openFile/openFiles : c'est
  /// donc elle qu'il faut redéfinir.
  override func application(_ application: NSApplication, open urls: [URL]) {
    for url in urls where url.isFileURL {
      if dartReady {
        flutterChannel?.invokeMethod("open_file", arguments: ["path": url.path])
      } else {
        pendingFiles.append(url.path)
      }
    }
  }

  @objc private func windowDidBecomeKey(_ notification: Notification) {
    // Mettre à jour le canal Flutter quand la fenêtre change
    if let window = notification.object as? NSWindow,
       let controller = window.contentViewController as? FlutterViewController {
      flutterChannel = FlutterMethodChannel(name: "tena/macos", binaryMessenger: controller.engine.binaryMessenger)
    }
  }

  // MARK: - Menu Bar Setup

  private func setupMacOSMenuBar() {
    let mainMenu = NSMenu()

    // --- Menu Application (KALIX) ---
    let appMenuItem = NSMenuItem()
    mainMenu.addItem(appMenuItem)
    let appMenu = NSMenu(title: "KALIX")

    appMenu.addItem(NSMenuItem(
      title: "À propos de KALIX",
      action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
      keyEquivalent: ""
    ))
    appMenu.addItem(NSMenuItem.separator())
    appMenu.addItem(NSMenuItem(
      title: "Préférences…",
      action: #selector(showPreferences),
      keyEquivalent: ","
    ))
    appMenu.addItem(NSMenuItem.separator())
    let servicesItem = NSMenuItem(
      title: "Services",
      action: nil,
      keyEquivalent: ""
    )
    // Un sous-menu neuf : celui du menu par défaut a déjà un parent, et le
    // réutiliser levait une exception qui interrompait tout le lancement.
    let servicesMenu = NSMenu(title: "Services")
    servicesItem.submenu = servicesMenu
    NSApp.servicesMenu = servicesMenu
    appMenu.addItem(servicesItem)
    appMenu.addItem(NSMenuItem.separator())
    appMenu.addItem(NSMenuItem(
      title: "Masquer KALIX",
      action: #selector(NSApplication.hide(_:)),
      keyEquivalent: "h"
    ))
    let hideOthersItem = NSMenuItem(
      title: "Masquer les autres",
      action: #selector(NSApplication.hideOtherApplications(_:)),
      keyEquivalent: "h"
    )
    hideOthersItem.keyEquivalentModifierMask = [.command, .option]
    appMenu.addItem(hideOthersItem)
    appMenu.addItem(NSMenuItem(
      title: "Tout afficher",
      action: #selector(NSApplication.unhideAllApplications(_:)),
      keyEquivalent: ""
    ))
    appMenu.addItem(NSMenuItem.separator())
    appMenu.addItem(NSMenuItem(
      title: "Quitter KALIX",
      action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q"
    ))
    appMenuItem.submenu = appMenu

    // --- Menu Fichier ---
    let fileMenuItem = NSMenuItem()
    mainMenu.addItem(fileMenuItem)
    let fileMenu = NSMenu(title: "Fichier")

    fileMenu.addItem(NSMenuItem(
      title: "Nouvelle transaction",
      action: #selector(newTransaction),
      keyEquivalent: "n"
    ))
    fileMenu.addItem(NSMenuItem.separator())
    fileMenu.addItem(NSMenuItem(
      title: "Importer CSV…",
      action: #selector(importCSV),
      keyEquivalent: "i"
    ))
    fileMenu.addItem(NSMenuItem(
      title: "Exporter CSV…",
      action: #selector(exportCSV),
      keyEquivalent: "e"
    ))
    fileMenu.addItem(NSMenuItem.separator())
    fileMenu.addItem(NSMenuItem(
      title: "Sauvegarde…",
      action: #selector(showBackups),
      keyEquivalent: "b"
    ))
    fileMenu.addItem(NSMenuItem(
      title: "Restauration…",
      action: #selector(showRestore),
      keyEquivalent: "r"
    ))
    fileMenu.addItem(NSMenuItem.separator())
    fileMenu.addItem(NSMenuItem(
      title: "Fermer la fenêtre",
      action: #selector(NSWindow.close),
      keyEquivalent: "w"
    ))
    fileMenuItem.submenu = fileMenu

    // --- Menu Édition ---
    let editMenuItem = NSMenuItem()
    mainMenu.addItem(editMenuItem)
    let editMenu = NSMenu(title: "Édition")
    // Annuler/Rétablir : aucune pile d'annulation n'existe côté Flutter
    // (lib/main.dart, case 'undo'/'redo' = TODO). Désactivés plutôt que
    // de simuler un effet qu'ils n'ont pas.
    let undoItem = NSMenuItem(
      title: "Annuler",
      action: nil,
      keyEquivalent: "z"
    )
    undoItem.isEnabled = false
    editMenu.addItem(undoItem)
    let redoItem = NSMenuItem(
      title: "Rétablir",
      action: nil,
      keyEquivalent: "Z"
    )
    redoItem.keyEquivalentModifierMask = [.command, .shift]
    redoItem.isEnabled = false
    editMenu.addItem(redoItem)
    editMenu.addItem(NSMenuItem.separator())
    editMenu.addItem(NSMenuItem(
      title: "Couper",
      action: #selector(NSText.cut(_:)),
      keyEquivalent: "x"
    ))
    editMenu.addItem(NSMenuItem(
      title: "Copier",
      action: #selector(NSText.copy(_:)),
      keyEquivalent: "c"
    ))
    editMenu.addItem(NSMenuItem(
      title: "Coller",
      action: #selector(NSText.paste(_:)),
      keyEquivalent: "v"
    ))
    editMenu.addItem(NSMenuItem(
      title: "Sélectionner tout",
      action: #selector(NSText.selectAll(_:)),
      keyEquivalent: "a"
    ))
    editMenu.addItem(NSMenuItem.separator())
    editMenu.addItem(NSMenuItem(
      title: "Rechercher",
      action: #selector(showSearch),
      keyEquivalent: "f"
    ))
    editMenuItem.submenu = editMenu

    // --- Menu Affichage ---
    let viewMenuItem = NSMenuItem()
    mainMenu.addItem(viewMenuItem)
    let viewMenu = NSMenu(title: "Affichage")

    viewMenu.addItem(NSMenuItem(
      title: "Basculer la barre latérale",
      action: #selector(toggleSidebar),
      keyEquivalent: "\\"
    ))
    viewMenu.addItem(NSMenuItem.separator())
    viewMenu.addItem(NSMenuItem(
      title: "Barre d'outils",
      action: #selector(toggleToolbar),
      keyEquivalent: "t"
    ))
    viewMenuItem.keyEquivalentModifierMask = [.command, .option]
    viewMenu.addItem(NSMenuItem.separator())
    viewMenu.addItem(NSMenuItem(
      title: "Zoom",
      action: #selector(NSWindow.performZoom(_:)),
      keyEquivalent: ""
    ))
    viewMenu.addItem(NSMenuItem(
      title: "Réduire",
      action: #selector(NSWindow.miniaturize(_:)),
      keyEquivalent: "m"
    ))
    viewMenu.addItem(NSMenuItem.separator())
    let fullScreenItem = NSMenuItem(
      title: "Plein écran",
      action: #selector(NSWindow.toggleFullScreen(_:)),
      keyEquivalent: "f"
    )
    fullScreenItem.keyEquivalentModifierMask = [.command, .control]
    viewMenu.addItem(fullScreenItem)
    viewMenuItem.submenu = viewMenu

    // --- Menu Aller (Navigation) ---
    let goMenuItem = NSMenuItem()
    mainMenu.addItem(goMenuItem)
    let goMenu = NSMenu(title: "Aller")

    let navItems = [
      ("Accueil", "1", 0),
      ("Budget", "2", 1),
      ("Transactions", "3", 2),
      ("Catégories", "4", 3),
      ("Objectifs", "5", 4),
      ("Prévisions", "6", 5),
      ("Patrimoine", "7", 6),
      ("IA KALIX (analyse locale)", "8", 7),
      ("Rapports", "9", 8),
      ("Documents", "0", 10),
      ("Notifications", "-", 11),
    ]

    for (title, key, index) in navItems {
      let item = NSMenuItem(
        title: title,
        action: #selector(navigateToModule(_:)),
        keyEquivalent: key
      )
      item.tag = index
      goMenu.addItem(item)
    }

    goMenu.addItem(NSMenuItem.separator())
    let accountItem = NSMenuItem(
      title: "Compte KALIX",
      action: #selector(navigateToModule(_:)),
      keyEquivalent: ""
    )
    accountItem.tag = 14
    goMenu.addItem(accountItem)
    let backupsItem = NSMenuItem(
      title: "Sauvegardes",
      action: #selector(navigateToModule(_:)),
      keyEquivalent: ""
    )
    backupsItem.tag = 15
    goMenu.addItem(backupsItem)
    let settingsItem = NSMenuItem(
      title: "Paramètres",
      action: #selector(navigateToModule(_:)),
      keyEquivalent: ""
    )
    settingsItem.tag = 16
    goMenu.addItem(settingsItem)
    let profileItem = NSMenuItem(
      title: "Mon profil",
      action: #selector(navigateToModule(_:)),
      keyEquivalent: ""
    )
    profileItem.tag = 18
    goMenu.addItem(profileItem)
    let securityItem = NSMenuItem(
      title: "Sécurité",
      action: #selector(navigateToModule(_:)),
      keyEquivalent: ""
    )
    securityItem.tag = 19
    goMenu.addItem(securityItem)

    goMenuItem.submenu = goMenu

    // --- Menu Fenêtre ---
    let windowMenuItem = NSMenuItem()
    mainMenu.addItem(windowMenuItem)
    let windowMenu = NSMenu(title: "Fenêtre")
    windowMenu.addItem(NSMenuItem(
      title: "Minimiser",
      action: #selector(NSWindow.miniaturize(_:)),
      keyEquivalent: "m"
    ))
    windowMenu.addItem(NSMenuItem(
      title: "Zoom",
      action: #selector(NSWindow.performZoom(_:)),
      keyEquivalent: ""
    ))
    windowMenu.addItem(NSMenuItem.separator())
    windowMenu.addItem(NSMenuItem(
      title: "Amener tout au premier plan",
      action: #selector(NSApplication.arrangeInFront(_:)),
      keyEquivalent: ""
    ))
    windowMenuItem.submenu = windowMenu

    // --- Menu Aide ---
    let helpMenuItem = NSMenuItem()
    mainMenu.addItem(helpMenuItem)
    let helpMenu = NSMenu(title: "Aide")
    let documentationItem = NSMenuItem(
      title: "Documentation KALIX",
      action: #selector(openDocumentation),
      keyEquivalent: "?"
    )
    documentationItem.keyEquivalentModifierMask = [.command, .shift]
    helpMenu.addItem(documentationItem)
    helpMenu.addItem(NSMenuItem(
      title: "Signaler un problème",
      action: #selector(reportIssue),
      keyEquivalent: ""
    ))
    helpMenuItem.submenu = helpMenu

    NSApplication.shared.mainMenu = mainMenu
  }

  // MARK: - Dock Menu Setup

  private func setupDockMenu() {
    let menu = NSMenu(title: "KALIX Dock Menu")

    // Actions rapides
    let newTransactionItem = NSMenuItem(
      title: "Nouvelle transaction",
      action: #selector(newTransaction),
      keyEquivalent: ""
    )
    newTransactionItem.image = NSImage(systemSymbolName: "plus.circle.fill", accessibilityDescription: "Nouvelle transaction")
    menu.addItem(newTransactionItem)

    let quickExpenseItem = NSMenuItem(
      title: "Dépense rapide",
      action: #selector(quickExpense),
      keyEquivalent: ""
    )
    quickExpenseItem.image = NSImage(systemSymbolName: "arrow.up.circle.fill", accessibilityDescription: "Dépense")
    menu.addItem(quickExpenseItem)

    let quickIncomeItem = NSMenuItem(
      title: "Revenu rapide",
      action: #selector(quickIncome),
      keyEquivalent: ""
    )
    quickIncomeItem.image = NSImage(systemSymbolName: "arrow.down.circle.fill", accessibilityDescription: "Revenu")
    menu.addItem(quickIncomeItem)

    menu.addItem(NSMenuItem.separator())

    // Navigation rapide
    let modules = [
      ("Accueil", 0),
      ("Budget", 1),
      ("Transactions", 2),
      ("Objectifs", 4),
      ("Prévisions", 5),
    ]

    for (title, index) in modules {
      let item = NSMenuItem(
        title: title,
        action: #selector(navigateToModule(_:)),
        keyEquivalent: ""
      )
      item.tag = index
      menu.addItem(item)
    }

    menu.addItem(NSMenuItem.separator())

    // Sauvegarde
    let backupItem = NSMenuItem(
      title: "Sauvegarder maintenant",
      action: #selector(quickBackup),
      keyEquivalent: ""
    )
    backupItem.image = NSImage(systemSymbolName: "externaldrive.fill", accessibilityDescription: "Sauvegarde")
    menu.addItem(backupItem)

    let syncItem = NSMenuItem(
      title: "Synchroniser",
      action: #selector(triggerSync),
      keyEquivalent: ""
    )
    syncItem.image = NSImage(systemSymbolName: "arrow.clockwise.circle.fill", accessibilityDescription: "Synchroniser")
    menu.addItem(syncItem)

    menu.addItem(NSMenuItem.separator())

    // Verrouiller
    let lockItem = NSMenuItem(
      title: "Verrouiller KALIX",
      action: #selector(lockApp),
      keyEquivalent: ""
    )
    lockItem.image = NSImage(systemSymbolName: "lock.fill", accessibilityDescription: "Verrouiller")
    menu.addItem(lockItem)

    self.dockMenu = menu
  }

  // MARK: - NSApplicationDelegate: Dock Menu

  override func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
    return dockMenu
  }

  // MARK: - Status Item (Menu Bar)

  private func setupStatusItem() {
    // L'icône dans la barre de menus est optionnelle, activée via les préférences
    let defaults = UserDefaults.standard
    let showInMenuBar = defaults.bool(forKey: "ShowInMenuBar")

    if showInMenuBar {
      createStatusItem()
    }
  }

  private func createStatusItem() {
    statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    if let button = statusItem?.button {
      button.image = NSImage(systemSymbolName: "eurosign.circle.fill", accessibilityDescription: "KALIX")
      button.image?.isTemplate = true
      button.toolTip = "KALIX - Gestion financière"
    }

    let menu = NSMenu()

    let newTransactionItem = NSMenuItem(
      title: "Nouvelle transaction",
      action: #selector(newTransaction),
      keyEquivalent: ""
    )
    newTransactionItem.image = NSImage(systemSymbolName: "plus.circle.fill", accessibilityDescription: "Nouvelle transaction")
    menu.addItem(newTransactionItem)

    let quickExpenseItem = NSMenuItem(
      title: "Dépense rapide",
      action: #selector(quickExpense),
      keyEquivalent: ""
    )
    quickExpenseItem.image = NSImage(systemSymbolName: "arrow.up.circle.fill", accessibilityDescription: "Dépense")
    menu.addItem(quickExpenseItem)

    let quickIncomeItem = NSMenuItem(
      title: "Revenu rapide",
      action: #selector(quickIncome),
      keyEquivalent: ""
    )
    quickIncomeItem.image = NSImage(systemSymbolName: "arrow.down.circle.fill", accessibilityDescription: "Revenu")
    menu.addItem(quickIncomeItem)

    menu.addItem(NSMenuItem.separator())

    let showAppItem = NSMenuItem(
      title: "Afficher KALIX",
      action: #selector(showMainWindow),
      keyEquivalent: ""
    )
    menu.addItem(showAppItem)

    menu.addItem(NSMenuItem.separator())

    let quitItem = NSMenuItem(
      title: "Quitter KALIX",
      action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q"
    )
    menu.addItem(quitItem)

    statusItem?.menu = menu
  }

  // MARK: - Actions du menu

  @objc private func showPreferences() {
    flutterChannel?.invokeMethod("navigate", arguments: ["index": 16]) // Paramètres
  }

  @objc private func newTransaction() {
    flutterChannel?.invokeMethod("new_transaction", arguments: ["type": "expense"])
  }

  @objc private func quickExpense() {
    flutterChannel?.invokeMethod("new_transaction", arguments: ["type": "expense", "quick": true])
  }

  @objc private func quickIncome() {
    flutterChannel?.invokeMethod("new_transaction", arguments: ["type": "income", "quick": true])
  }

  @objc private func importCSV() {
    flutterChannel?.invokeMethod("import_csv", arguments: nil)
  }

  @objc private func exportCSV() {
    flutterChannel?.invokeMethod("export_csv", arguments: nil)
  }

  @objc private func showBackups() {
    flutterChannel?.invokeMethod("navigate", arguments: ["index": 15]) // Sauvegardes
  }

  @objc private func showRestore() {
    flutterChannel?.invokeMethod("restore_backup", arguments: nil)
  }

  @objc private func showSearch() {
    flutterChannel?.invokeMethod("show_search", arguments: nil)
  }

  @objc private func toggleSidebar() {
    flutterChannel?.invokeMethod("toggle_sidebar", arguments: nil)
  }

  @objc private func toggleToolbar() {
    if let window = NSApplication.shared.keyWindow {
      window.toolbar?.isVisible.toggle()
    }
  }

  @objc private func navigateToModule(_ sender: NSMenuItem) {
    flutterChannel?.invokeMethod("navigate", arguments: ["index": sender.tag])
  }

  @objc private func quickBackup() {
    flutterChannel?.invokeMethod("quick_backup", arguments: nil)
  }

  @objc private func triggerSync() {
    flutterChannel?.invokeMethod("sync", arguments: nil)
  }

  @objc private func lockApp() {
    flutterChannel?.invokeMethod("lock", arguments: nil)
  }

  @objc private func showMainWindow() {
    NSApp.activate(ignoringOtherApps: true)
    if let window = NSApplication.shared.windows.first {
      window.makeKeyAndOrderFront(nil)
    }
  }

  @objc private func openDocumentation() {
    if let url = URL(string: "https://kalix-site-presentation.pages.dev/") {
      NSWorkspace.shared.open(url)
    }
  }

  @objc private func reportIssue() {
    if let url = URL(string: "https://github.com/loberquier841/kalix-/issues") {
      NSWorkspace.shared.open(url)
    }
  }

  // MARK: - Public API pour Flutter

  func setShowInMenuBar(_ show: Bool) {
    let defaults = UserDefaults.standard
    defaults.set(show, forKey: "ShowInMenuBar")

    if show && statusItem == nil {
      createStatusItem()
    } else if !show && statusItem != nil {
      NSStatusBar.system.removeStatusItem(statusItem!)
      statusItem = nil
    }
  }
}