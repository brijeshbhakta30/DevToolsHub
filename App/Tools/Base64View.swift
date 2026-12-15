import AppKit
import DevTools
import Observation
import SwiftUI

@MainActor
@Observable
final class Base64Model {
    enum Mode: String, CaseIterable { case encode = "Encode", decode = "Decode" }
    struct LoadedFile { let name: String; let data: Data }

    var mode = Mode.encode { didSet { if mode != oldValue { update() } } }
    var input = "" { didSet { if input != oldValue { update() } } }
    var urlSafe = false { didSet { if urlSafe != oldValue { update() } } }
    private(set) var file: LoadedFile?
    private(set) var output = ""
    private(set) var decoded: Data?
    private(set) var message: String?

    private static let displayLimit = 200_000
    private static let fileLimit = 50_000_000

    /// Very long text makes the window slow, so only the start is shown. Copy still copies it all.
    var displayedOutput: String {
        output.utf8.count > Self.displayLimit ? output.prefix(Self.displayLimit) + "…" : output
    }
    var isShortened: Bool { output.utf8.count > Self.displayLimit }

    func update() {
        output = ""
        decoded = nil
        message = nil
        switch mode {
        case .encode:
            output = Base64Codec.encode(file?.data ?? Data(input.utf8), urlSafe: urlSafe)
        case .decode:
            guard !input.isEmpty else { return }
            do {
                let data = try Base64Codec.decode(input)
                decoded = data
                if let text = String(data: data, encoding: .utf8) {
                    output = text
                } else {
                    message = "This is a file or other binary data (\(data.count.formatted(.byteCount(style: .file)))). Save it to open it."
                }
            } catch {
                message = error.localizedDescription
            }
        }
    }

    func clearFile() {
        file = nil
        update()
    }

    func chooseFile() async {
        let panel = NSOpenPanel()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= Self.fileLimit else { throw ToolError("Choose a file smaller than 50 MB.") }
            let data = try await Task.detached { try Data(contentsOf: url) }.value
            file = LoadedFile(name: url.lastPathComponent, data: data)
            update()
        } catch {
            message = error.localizedDescription
        }
    }

    func saveDecoded() {
        guard let decoded else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "decoded"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try decoded.write(to: url, options: .atomic) }
        catch { message = error.localizedDescription }
    }

    /// Uses the result as the new input, to check that it converts back.
    func swap() {
        let result = output
        file = nil
        mode = mode == .encode ? .decode : .encode
        input = result
    }
}

struct Base64View: View {
    @Bindable var model: Base64Model

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                Picker("Mode", selection: $model.mode) {
                    ForEach(Base64Model.Mode.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                if model.mode == .encode {
                    Toggle("URL-safe", isOn: $model.urlSafe)
                        .help("Uses - and _ instead of + and /, with no = at the end")
                }
                Spacer()
                Button("Swap", systemImage: "arrow.up.arrow.down") { model.swap() }
                    .disabled(model.output.isEmpty)
                    .help("Use the result as the input")
            }
            Pane(model.mode == .encode ? "Text or file" : "Base64") {
                if model.mode == .encode, let file = model.file {
                    ContentUnavailableView {
                        Label(file.name, systemImage: "doc")
                    } description: {
                        Text(file.data.count.formatted(.byteCount(style: .file)))
                    } actions: {
                        Button("Remove File") { model.clearFile() }
                    }
                } else {
                    CodeEditor("Input", text: $model.input)
                }
            } actions: {
                if model.mode == .encode {
                    Button("Choose File…") { Task { await model.chooseFile() } }
                }
                Button("Paste") {
                    model.clearFile()
                    paste(into: &model.input)
                }
            }
            if let message = model.message { ErrorLabel(message) }
            Pane(model.mode == .encode ? "Base64" : "Text") {
                CodeEditor("Result", output: model.displayedOutput)
            } actions: {
                if model.isShortened {
                    Text("Showing the start only").foregroundStyle(.secondary)
                }
                if model.decoded != nil { Button("Save as File…") { model.saveDecoded() } }
                CopyButton(text: model.output)
            }
        }
        .padding()
        .navigationTitle("Base64")
    }
}
