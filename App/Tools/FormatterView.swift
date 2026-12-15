import AppKit
import DevTools
import Observation
import SwiftUI

@MainActor
@Observable
final class FormatterModel {
    var language = FormatLanguage.json {
        didSet {
            guard language != oldValue else { return }
            if !language.actions.contains(action) { action = .format }
            update()
        }
    }
    var action = FormatAction.format { didSet { if action != oldValue { update() } } }
    var indent = FormatIndent.two { didSet { if indent != oldValue { update() } } }
    var input = "" { didSet { if input != oldValue { update(afterTyping: true) } } }
    private(set) var output = ""
    private(set) var message: String?
    @ObservationIgnored private var work: Task<Void, Never>?

    private func update(afterTyping: Bool = false) {
        work?.cancel()
        guard !input.allSatisfy(\.isWhitespace) else {
            output = ""
            message = nil
            return
        }
        work = Task { [action, language, input, indent] in
            if afterTyping { try? await Task.sleep(for: .milliseconds(250)) }
            guard !Task.isCancelled else { return }
            let result: Result<String, any Error>
            do { result = .success(try await TextFormatter.run(action, language, input, indent: indent)) }
            catch { result = .failure(error) }
            guard !Task.isCancelled else { return } // Something newer replaced this.
            switch result {
            case .success(let text):
                output = text
                message = nil
            case .failure(let error):
                output = ""
                message = error.localizedDescription
            }
        }
    }
}

struct FormatterView: View {
    @Bindable var model: FormatterModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                Picker("Language", selection: $model.language) {
                    ForEach(FormatLanguage.allCases, id: \.self) { Text($0.title) }
                }
                .fixedSize()
                Picker("Action", selection: $model.action) {
                    ForEach(model.language.actions, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                if model.action != .minify {
                    Picker("Indent", selection: $model.indent) {
                        ForEach(FormatIndent.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .fixedSize()
                }
                Spacer()
            }
            HSplitView {
                Pane("Input") {
                    CodeEditor("Input", text: $model.input)
                } actions: {
                    Button("Paste") { paste(into: &model.input) }
                }
                .frame(minWidth: 180)
                .padding(.trailing, 6)
                Pane("Result") {
                    CodeEditor("Result", output: model.output)
                } actions: {
                    CopyButton(text: model.output)
                }
                .frame(minWidth: 180)
                .padding(.leading, 6)
            }
            if let message = model.message { ErrorLabel(message) }
        }
        .padding()
        .navigationTitle("Formatter")
    }
}
