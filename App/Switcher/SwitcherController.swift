import AppKit
import Core
import Observation
import Windows

/// The window switcher's settings, shared by the pop-up and the main window.
@MainActor
@Observable
final class SwitcherController {
    private enum Key {
        static let enabled = "switcher.enabled"
        static let showsPreviews = "switcher.showsPreviews"
        static let otherDesktops = "switcher.otherDesktops"
        static let minimized = "switcher.minimized"
    }

    let previews = WindowPreviews()
    @ObservationIgnored let catalog = WindowCatalog(ownWindows: SwitcherController.ownWindows)
    @ObservationIgnored var onEnabledChange: (Bool) -> Void = { _ in }
    @ObservationIgnored private let defaults = UserDefaults.standard

    /// Off until the user turns it on, like everything that takes over a shortcut other apps may use.
    var isEnabled: Bool {
        didSet {
            guard isEnabled != oldValue else { return }
            defaults.set(isEnabled, forKey: Key.enabled)
            if isEnabled {
                catalog.start()
            } else {
                catalog.stop()
                previews.clear()
            }
            onEnabledChange(isEnabled)
        }
    }

    var showsPreviews: Bool {
        didSet {
            defaults.set(showsPreviews, forKey: Key.showsPreviews)
            if !showsPreviews { previews.clear() }
        }
    }
    var includesOtherDesktops: Bool {
        didSet { defaults.set(includesOtherDesktops, forKey: Key.otherDesktops) }
    }
    /// Covers minimized windows and windows of hidden apps.
    var includesMinimized: Bool {
        didSet { defaults.set(includesMinimized, forKey: Key.minimized) }
    }

    init() {
        defaults.register(defaults: [Key.showsPreviews: true, Key.otherDesktops: true, Key.minimized: true])
        isEnabled = defaults.bool(forKey: Key.enabled)
        showsPreviews = defaults.bool(forKey: Key.showsPreviews)
        includesOtherDesktops = defaults.bool(forKey: Key.otherDesktops)
        includesMinimized = defaults.bool(forKey: Key.minimized)
        if isEnabled { catalog.start() }
    }

    func loadWindows() -> (windows: [WindowEntry], startsWithCurrent: Bool) {
        let result = catalog.load()
        let windows = result.windows.filter { window in
            switch window.place {
            case .onScreen: true
            case .otherDesktop: includesOtherDesktops
            case .minimized, .hidden: includesMinimized
            }
        }
        return (windows, result.startsWithCurrent)
    }

    func focus(_ entry: WindowEntry) {
        catalog.markUsed(entry.id)
        guard entry.pid == ProcessInfo.processInfo.processIdentifier else { return entry.focus() }
        let window = NSApp.windows.first { $0.windowNumber == Int(entry.id) }
        if window?.isMiniaturized == true { window?.deminiaturize(nil) }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private static func ownWindows() -> [WindowCatalog.OwnWindow] {
        NSApp.windows
            .filter { $0.canBecomeMain && ($0.isVisible || $0.isMiniaturized) && $0.windowNumber > 0 }
            .map { .init(id: CGWindowID($0.windowNumber), title: $0.title, isMinimized: $0.isMiniaturized) }
    }
}
