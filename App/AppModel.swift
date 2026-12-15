import Carbon.HIToolbox
import Core
import Observation
import ServiceManagement

/// What is selected in the sidebar.
enum SidebarItem: Hashable {
    case tool(String)
    case general
    case shortcuts
    case permissions
}

/// State shared by the window, menu bar item and shortcuts.
@MainActor
@Observable
final class AppModel {
    static let openHub = HotkeyAction(
        id: "openHub", title: "Show or hide DevTools Hub",
        defaultCombo: KeyCombo(keyCode: kVK_ANSI_D, modifiers: controlKey | optionKey | cmdKey))

    static let clipboardHistory = HotkeyAction(
        id: "clipboardHistory", title: "Show clipboard history",
        defaultCombo: KeyCombo(keyCode: kVK_ANSI_V, modifiers: optionKey | cmdKey))

    var selection: SidebarItem? = .tool(Tool.all[0].id)
    /// Keeps the app in the Dock and ⌘Tab when its window is closed.
    var staysInDock = UserDefaults.standard.bool(forKey: "staysInDock") {
        didSet {
            UserDefaults.standard.set(staysInDock, forKey: "staysInDock")
            onStaysInDockChange()
        }
    }
    @ObservationIgnored var onStaysInDockChange: () -> Void = {}

    let permissions = PermissionCenter()
    let clipboard = ClipboardController()

    // Kept here so what you typed is still there after switching tools. Never saved to disk.
    let jwt = JWTModel()
    let base64 = Base64Model()
    let uuid = UUIDModel()
    let password = PasswordModel()
    let formatter = FormatterModel()
    let diff = DiffModel()

    private(set) var hotkeys: HotkeyCenter!
    @ObservationIgnored var onHotkey: (String) -> Void = { _ in }

    init() {
        hotkeys = HotkeyCenter(
            actions: [Self.openHub, Self.clipboardHistory], registrar: CarbonHotkeyRegistrar(),
            disabled: clipboard.isEnabled ? [] : [Self.clipboardHistory.id]
        ) { [weak self] id in self?.onHotkey(id) }
        clipboard.onEnabledChange = { [weak self] in self?.hotkeys.setEnabled($0, for: Self.clipboardHistory) }
    }
}

/// Opens the app at login. macOS stores this setting, so we always read it back from there.
@MainActor
@Observable
final class LoginItem {
    private(set) var status = SMAppService.mainApp.status
    private(set) var errorMessage: String?

    var isOn: Bool { status == .enabled || status == .requiresApproval }

    func set(_ enabled: Bool) {
        errorMessage = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
    }

    func refresh() { status = SMAppService.mainApp.status }
}
