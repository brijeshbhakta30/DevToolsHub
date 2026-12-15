import AppKit
import Core
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private let model = AppModel()
    private lazy var clipboardPanel = ClipboardPanelController(
        controller: model.clipboard, hotkeys: model.hotkeys)
    private lazy var switcherPanel = SwitcherPanelController(
        controller: model.switcher, hotkeys: model.hotkeys,
        onMissingPermission: { [weak self] in
            self?.model.selection = .tool("switcher")
            self?.showMainWindow()
        })
    private var statusItem: NSStatusItem?
    private var window: NSWindow?
    private let openItem = NSMenuItem(
        title: "Open DevTools Hub", action: #selector(showMainWindow), keyEquivalent: "")

    private let clipboardItem = NSMenuItem(
        title: "Clipboard History", action: #selector(showClipboardHistory), keyEquivalent: "")

    @objc private func showClipboardHistory() { clipboardPanel.toggle() }

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.onHotkey = { [weak self] id in
            // Both pop-ups capture keys, so only one can be open.
            if id != AppModel.windowSwitcher.id { self?.switcherPanel.cancel() }
            switch id {
            case AppModel.openHub.id: self?.toggleMainWindow()
            case AppModel.clipboardHistory.id: self?.clipboardPanel.toggle()
            case AppModel.windowSwitcher.id:
                self?.clipboardPanel.close()
                self?.switcherPanel.advance()
            default: break
            }
        }
        addStatusItem()
        model.onStaysInDockChange = { [weak self] in self?.updateDockPresence() }
        updateDockPresence()

        // First launch: show the window, since a lone menu bar icon is easy to miss.
        if !UserDefaults.standard.bool(forKey: "hasLaunched") {
            UserDefaults.standard.set(true, forKey: "hasLaunched")
            showMainWindow()
        }
        if model.permissions.shouldRemindAtLaunch { showPermissionReminder() }
    }

    /// Called only at launch, so it appears at most once each time the app is opened.
    private func showPermissionReminder() {
        showMainWindow()
        guard let window else { return }
        let alert = NSAlert()
        alert.messageText = "DevTools Hub is missing some permissions"
        alert.informativeText = model.permissions.missing
            .map { "\($0.title): \($0.reason)" }
            .joined(separator: "\n\n")
        alert.addButton(withTitle: "Review Permissions")
        alert.addButton(withTitle: "Not Now").keyEquivalent = "\u{1b}" // Esc
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Don’t remind me again"
        alert.beginSheetModal(for: window) { [model] response in
            if alert.suppressionButton?.state == .on { model.permissions.remindsAtLaunch = false }
            if response == .alertFirstButtonReturn { model.selection = .permissions }
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        model.permissions.refresh()
    }

    /// Opening the app again from Finder or Spotlight shows the window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showMainWindow()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.clipboard.history.finishWriting()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    @objc func showSettings() {
        model.selection = .general
        showMainWindow()
    }

    @objc private func showMainWindow() {
        let window = window ?? makeWindow()
        self.window = window
        updateDockPresence(isWindowOpen: true)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func toggleMainWindow() {
        if let window, window.isVisible, window.isKeyWindow {
            window.performClose(nil)
        } else {
            showMainWindow()
        }
    }

    func windowWillClose(_ notification: Notification) {
        updateDockPresence(isWindowOpen: false)
    }

    /// The app is in the Dock and ⌘Tab while its window is open, or always if the user chose that.
    private func updateDockPresence(isWindowOpen: Bool? = nil) {
        let isOpen = isWindowOpen ?? (window.map { $0.isVisible || $0.isMiniaturized } ?? false)
        let policy: NSApplication.ActivationPolicy = isOpen || model.staysInDock ? .regular : .accessory
        if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 920, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.title = "DevTools Hub"
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(rootView: MainView(model: model))
        window.setContentSize(NSSize(width: 920, height: 600))
        window.contentMinSize = NSSize(width: 680, height: 420)
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("MainWindow")
        return window
    }

    private func addStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = MenuBarIcon.make()
        let menu = NSMenu()
        menu.delegate = self
        openItem.target = self
        menu.addItem(openItem)
        clipboardItem.target = self
        menu.addItem(clipboardItem)
        let settings = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: "")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "Quit DevTools Hub", action: #selector(NSApplication.terminate), keyEquivalent: ""))
        item.menu = menu
        statusItem = item
    }

    func menuWillOpen(_ menu: NSMenu) {
        let combo = model.hotkeys.combos[AppModel.openHub.id]
        openItem.badge = combo.map { NSMenuItemBadge(string: $0.displayString) }
        let clipboardCombo = model.hotkeys.combos[AppModel.clipboardHistory.id]
        clipboardItem.badge = clipboardCombo.map { NSMenuItemBadge(string: $0.displayString) }
        clipboardItem.isHidden = !model.clipboard.isEnabled
    }
}
