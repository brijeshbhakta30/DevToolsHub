import DevTools
import Foundation

enum TextFile {
    private static let limit = 500_000_000

    static func read(_ url: URL) async throws -> String {
        try await inBackground {
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= limit else { throw ToolError("Choose a file smaller than 500 MB.") }
            // Not memory-mapped: the app would crash if something shortened the file while it's open.
            let data = try Data(contentsOf: url)
            if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]),
               var text = String(data: data, encoding: .utf16) {
                text.makeContiguousUTF8()
                return text
            }
            let body = data.starts(with: [0xEF, 0xBB, 0xBF]) ? data.dropFirst(3) : data
            guard let text = String(validating: body, as: UTF8.self) else { throw ToolError("“\(url.lastPathComponent)” isn’t a text file.") }
            return text
        }
    }

    static func write(_ text: String, to url: URL) async throws {
        try await inBackground { try Data(text.utf8).write(to: url, options: .atomic) }
    }
}

/// Runs slow work off the main thread, and cancels it along with the task that's waiting for it.
func inBackground<Value: Sendable>(_ work: @escaping @Sendable () throws -> Value) async throws -> Value {
    let task = Task.detached(priority: .userInitiated) { try work() }
    return try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
}
