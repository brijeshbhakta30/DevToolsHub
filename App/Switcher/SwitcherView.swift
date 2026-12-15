import AppKit
import Core
import SwiftUI
import Windows

/// The switcher's screen in the main window.
struct SwitcherView: View {
    @Bindable var controller: SwitcherController
    let hotkeys: HotkeyCenter
    let permissions: PermissionCenter

    private var shortcut: String { hotkeys.combos[AppModel.windowSwitcher.id]?.displayString ?? "your shortcut" }

    var body: some View {
        Group {
            if controller.isEnabled { settings } else { intro }
        }
        .navigationTitle("Window Switcher")
        .task {
            // Permissions can change while this screen is open, and macOS doesn't announce it.
            while !Task.isCancelled {
                permissions.refresh()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private var intro: some View {
        ContentUnavailableView {
            Label("Window Switcher", systemImage: "macwindow.on.rectangle")
        } description: {
            Text("Switch between windows instead of apps. Press \(shortcut) to open it.")
            Text("⌘Tab keeps working as usual.")
        } actions: {
            Button("Turn On") { controller.isEnabled = true }.buttonStyle(.borderedProminent)
        }
    }

    private var settings: some View {
        Form {
            Section {
                Toggle("Switch windows with \(shortcut)", isOn: $controller.isEnabled)
                if !permissions.granted.contains(.accessibility) {
                    permissionRow(.accessibility, "Needs Accessibility to find and switch windows.")
                }
            }
            Section("Show") {
                Toggle("Window previews", isOn: $controller.showsPreviews)
                if controller.showsPreviews, !permissions.granted.contains(.screenRecording) {
                    permissionRow(.screenRecording, "Needs Screen Recording. Until then, you’ll see app icons.")
                }
                Toggle("Windows on other desktops", isOn: $controller.includesOtherDesktops)
                Toggle("Minimized and hidden windows", isOn: $controller.includesMinimized)
            }
            Section("Keys") {
                LabeledContent("Next window", value: shortcut)
                LabeledContent("Previous window", value: "Add ⇧")
                LabeledContent("Move around", value: "Arrow keys")
                LabeledContent("Close the selected window", value: "W")
                LabeledContent("Cancel", value: "Esc")
            }
        }
        .formStyle(.grouped)
    }

    private func permissionRow(_ permission: Permission, _ message: String) -> some View {
        LabeledContent {
            if permissions.requested.contains(permission) {
                Button("Open Settings") { permissions.openSettings(for: permission) }
            } else {
                Button("Allow…") { permissions.request(permission) }
            }
        } label: {
            Label(message, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        }
    }
}

/// The pop-up's contents.
struct SwitcherPanelView: View {
    let state: SwitcherState
    let previews: WindowPreviews?
    let choose: (Int) -> Void

    var body: some View {
        let layout = state.layout
        let columns = Array(
            repeating: GridItem(.fixed(layout.tile.width), spacing: SwitcherLayout.spacing), count: layout.columns)
        ScrollViewReader { scroll in
            ScrollView {
                LazyVGrid(columns: columns, spacing: SwitcherLayout.spacing) {
                    ForEach(Array(state.windows.enumerated()), id: \.element.id) { index, window in
                        SwitcherTile(
                            window: window, preview: previews?.images[window.id],
                            isSelected: index == state.selection.index)
                            .frame(width: layout.tile.width, height: layout.tile.height)
                            .contentShape(.rect)
                            .onTapGesture { choose(index) }
                    }
                }
                .padding(SwitcherLayout.padding)
            }
            .scrollIndicators(.never)
            .onChange(of: state.selected?.id) { _, id in
                if let id { scroll.scrollTo(id) }
            }
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .background(.regularMaterial, in: .rect(cornerRadius: 20))
        .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(.separator) }
    }
}

private struct SwitcherTile: View {
    let window: WindowEntry
    let preview: CGImage?
    let isSelected: Bool

    private var icon: NSImage {
        NSRunningApplication(processIdentifier: window.pid)?.icon ?? NSWorkspace.shared.icon(for: .applicationBundle)
    }

    var body: some View {
        VStack(spacing: 6) {
            Group {
                if let preview {
                    Image(decorative: preview, scale: 1)
                        .resizable().interpolation(.high).scaledToFit()
                        .clipShape(.rect(cornerRadius: 5))
                } else {
                    Image(nsImage: icon).resizable().scaledToFit().frame(maxWidth: 64, maxHeight: 64)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack(spacing: 5) {
                if preview != nil { Image(nsImage: icon).resizable().frame(width: 18, height: 18) }
                Text(window.title).font(.callout).lineLimit(1).truncationMode(.tail)
                if let symbol = placeSymbol {
                    Image(systemName: symbol).font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(height: 20)
        }
        .padding(8)
        .background(isSelected ? Color.accentColor.opacity(0.3) : .clear, in: .rect(cornerRadius: 10))
        .overlay {
            if isSelected { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.accentColor, lineWidth: 2) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(window.title), \(window.appName)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var placeSymbol: String? {
        switch window.place {
        case .onScreen: nil
        case .otherDesktop: "rectangle.on.rectangle"
        case .minimized: "arrow.down.right.and.arrow.up.left"
        case .hidden: "eye.slash"
        }
    }
}
