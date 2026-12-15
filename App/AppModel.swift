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

    var selection: SidebarItem? = .tool(Tool.all[0].id)
    let permissions = PermissionCenter()
    private(set) var hotkeys: HotkeyCenter!
    @ObservationIgnored var onHotkey: (String) -> Void = { _ in }

    init() {
        hotkeys = HotkeyCenter(actions: [Self.openHub], registrar: CarbonHotkeyRegistrar()) {
            [weak self] id in self?.onHotkey(id)
        }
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
