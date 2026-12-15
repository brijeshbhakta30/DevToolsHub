import AppKit
import SwiftUI

/// A titled box with optional buttons on the right.
struct Pane<Content: View, Actions: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    init(
        _ title: String, @ViewBuilder content: () -> Content,
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.title = title
        self.content = content()
        self.actions = actions()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                actions
            }
            .frame(minHeight: 24)
            content
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(.rect(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(.separator) }
        }
    }
}

/// Copies text and briefly confirms it.
struct CopyButton: View {
    let text: String
    var isSecret = false
    @State private var copied = false

    var body: some View {
        Button(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") {
            copy(text, isSecret: isSecret)
            copied = true
        }
        .disabled(text.isEmpty)
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }
}

@MainActor
func copy(_ text: String, isSecret: Bool = false) {
    let pasteboard = NSPasteboard.general
    // Secrets stay off Universal Clipboard and are marked so clipboard managers skip them.
    pasteboard.prepareForNewContents(with: isSecret ? .currentHostOnly : [])
    pasteboard.setString(text, forType: .string)
    if isSecret {
        pasteboard.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
    }
}

@MainActor
func paste(into text: inout String) {
    if let value = NSPasteboard.general.string(forType: .string) { text = value }
}

struct ErrorLabel: View {
    let message: String
    init(_ message: String) { self.message = message }

    var body: some View {
        Label(message, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.orange)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }
}
