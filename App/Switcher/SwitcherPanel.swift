import AppKit
import Carbon.HIToolbox
import Core
import Observation
import SwiftUI
import Windows

/// What the pop-up is showing.
@MainActor
@Observable
final class SwitcherState {
    var windows: [WindowEntry]
    var selection: SwitcherSelection
    var layout: SwitcherLayout

    init(windows: [WindowEntry], startsWithCurrent: Bool, layout: SwitcherLayout) {
        self.windows = windows
        self.layout = layout
        selection = SwitcherSelection(count: windows.count, startsWithCurrent: startsWithCurrent)
    }

    var selected: WindowEntry? {
        windows.indices.contains(selection.index) ? windows[selection.index] : nil
    }
}

/// Runs the switcher: hold ⌥, press Tab to move along, let go to switch.
///
/// The pop-up never takes the keyboard from the app in front. Its keys are captured as shortcuts, and
/// letting go of ⌥ is noticed by checking the keyboard, which needs no extra permission.
@MainActor
final class SwitcherPanelController {
    /// Lets a click choose a window even though the pop-up isn't active.
    private final class ClickThroughView<Content: View>: NSHostingView<Content> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    /// A quick press switches without showing the pop-up, so it doesn't flash.
    private static let delayBeforeShowing: TimeInterval = 0.12

    private let controller: SwitcherController
    private let hotkeys: HotkeyCenter
    private let onMissingPermission: () -> Void
    private var state: SwitcherState?
    private var panel: NSPanel?
    private var timer: Timer?
    private var clickMonitor: Any?
    private var openedAt = Date.distantPast
    private var screen: NSScreen?

    init(controller: SwitcherController, hotkeys: HotkeyCenter, onMissingPermission: @escaping () -> Void) {
        self.controller = controller
        self.hotkeys = hotkeys
        self.onMissingPermission = onMissingPermission
    }

    /// The shortcut was pressed: opens the switcher, or moves along if it's already open.
    func advance() {
        if state != nil { move { $0.step(1) } } else { open() }
    }

    func cancel() { close() }

    private func open() {
        guard PermissionCenter.systemStatus(.accessibility) else { return onMissingPermission() }
        guard let combo = hotkeys.combos[AppModel.windowSwitcher.id] else { return }
        let (windows, startsWithCurrent) = controller.loadWindows()
        guard !windows.isEmpty else { return NSSound.beep() }

        screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        state = SwitcherState(
            windows: windows, startsWithCurrent: startsWithCurrent, layout: layout(for: windows.count))
        openedAt = Date()
        captureKeys(combo)

        // A shortcut such as F13 has nothing to hold, so it stays open until you choose.
        let held = combo.heldFlags
        if held.isEmpty { return show() }
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkKeys(held) }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func checkKeys(_ held: NSEvent.ModifierFlags) {
        if !NSEvent.modifierFlags.isSuperset(of: held) {
            choose()
        } else if panel == nil, Date().timeIntervalSince(openedAt) >= Self.delayBeforeShowing {
            show()
        }
    }

    private func captureKeys(_ combo: KeyCombo) {
        let held = Int(combo.modifiers) & ~shiftKey
        func key(_ code: Int, _ action: @escaping () -> Void) -> (KeyCombo, () -> Void) {
            (KeyCombo(keyCode: code, modifiers: held), action)
        }
        let backwards = KeyCombo(keyCode: Int(combo.keyCode), modifiers: Int(combo.modifiers) ^ shiftKey)
        hotkeys.capture([
            (backwards, { [weak self] in self?.move { $0.step(-1) } }),
            key(kVK_RightArrow) { [weak self] in self?.move { $0.step(1) } },
            key(kVK_LeftArrow) { [weak self] in self?.move { $0.step(-1) } },
            key(kVK_DownArrow) { [weak self] in self?.moveRow(1) },
            key(kVK_UpArrow) { [weak self] in self?.moveRow(-1) },
            key(kVK_Return) { [weak self] in self?.choose() },
            key(kVK_Escape) { [weak self] in self?.close() },
            key(KeyCombo.keyCode(for: "W").map(Int.init) ?? kVK_ANSI_W) { [weak self] in self?.closeSelected() },
        ])
    }

    private func show() {
        guard let state else { return }
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.animationBehavior = .none
        panel.contentView = ClickThroughView(rootView: SwitcherPanelView(
            state: state, previews: controller.showsPreviews ? controller.previews : nil,
            choose: { [weak self] index in
                self?.state?.selection.select(index)
                self?.choose()
            }))
        self.panel = panel
        place(panel)
        panel.orderFrontRegardless()
        announce()
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
        updatePreviews()
    }

    private func updatePreviews() {
        guard let state, controller.showsPreviews else { return }
        controller.previews.update(
            state.windows.map(\.id), maxPixels: state.layout.tile.width * (screen?.backingScaleFactor ?? 2))
    }

    private func layout(for count: Int) -> SwitcherLayout {
        let area = screen?.visibleFrame.size ?? CGSize(width: 1200, height: 800)
        return SwitcherLayout(
            count: count, showsPreviews: controller.showsPreviews && PermissionCenter.systemStatus(.screenRecording),
            available: CGSize(width: area.width * 0.9, height: area.height * 0.85))
    }

    private func place(_ panel: NSPanel) {
        guard let state, let area = screen?.visibleFrame else { return }
        let size = state.layout.size
        panel.setFrame(
            NSRect(x: area.midX - size.width / 2, y: area.midY - size.height / 2, width: size.width, height: size.height),
            display: true)
    }

    private func move(_ change: (inout SwitcherSelection) -> Void) {
        guard let state else { return }
        change(&state.selection)
        announce()
    }

    private func moveRow(_ rows: Int) {
        guard let columns = state?.layout.columns else { return }
        move { $0.stepRow(rows, columns: columns) }
    }

    /// For VoiceOver, which doesn't follow a window that isn't active.
    private func announce() {
        guard let panel, let window = state?.selected else { return }
        NSAccessibility.post(element: panel, notification: .announcementRequested, userInfo: [
            .announcement: "\(window.title), \(window.appName)", .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }

    private func choose() {
        let window = state?.selected
        close()
        if let window { controller.focus(window) }
    }

    private func closeSelected() {
        guard let window = state?.selected, window.canClose else { return NSSound.beep() }
        window.close()
        Task { [weak self, state] in
            // Checks again instead of assuming it closed, since the app may ask about unsaved changes.
            try? await Task.sleep(for: .milliseconds(300))
            guard let self, let state, self.state === state else { return }
            let windows = controller.loadWindows().windows
            guard !windows.isEmpty else { return close() }
            state.windows = windows
            state.selection.resize(to: windows.count)
            state.layout = layout(for: windows.count)
            if let panel { place(panel) }
        }
    }

    private func close() {
        timer?.invalidate()
        timer = nil
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
        if state != nil { hotkeys.releaseCaptured() }
        state = nil
        controller.previews.stop()
        panel?.close()
        panel = nil
    }
}

private extension KeyCombo {
    /// The keys to keep holding. Shift isn't one, because it reverses direction.
    var heldFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if modifiers & UInt32(cmdKey) != 0 { flags.insert(.command) }
        if modifiers & UInt32(optionKey) != 0 { flags.insert(.option) }
        if modifiers & UInt32(controlKey) != 0 { flags.insert(.control) }
        return flags
    }
}
