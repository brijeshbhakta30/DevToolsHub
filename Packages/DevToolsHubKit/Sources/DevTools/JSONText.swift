import Foundation

/// Reformats JSON without rebuilding it, so key order, large numbers and escapes stay as written.
public enum JSONText {
    public static func format(_ text: String, indent: String = "  ") throws -> String {
        try rewrite(text, indent: indent)
    }

    public static func minify(_ text: String) throws -> String {
        try rewrite(text, indent: nil)
    }

    private static func rewrite(_ text: String, indent: String?) throws -> String {
        try validate(text)
        var output: [UInt8] = []
        output.reserveCapacity(text.utf8.count)
        let indentBytes = indent.map { Array($0.utf8) }
        var depth = 0
        var inString = false
        var escaped = false
        var justOpened = false

        func newLine() {
            guard let indentBytes else { return }
            output.append(UInt8(ascii: "\n"))
            for _ in 0..<depth { output.append(contentsOf: indentBytes) }
        }

        for byte in text.utf8 {
            if inString {
                output.append(byte)
                if escaped { escaped = false }
                else if byte == UInt8(ascii: "\\") { escaped = true }
                else if byte == UInt8(ascii: "\"") { inString = false }
                continue
            }
            switch byte {
            case UInt8(ascii: " "), UInt8(ascii: "\t"), UInt8(ascii: "\r"), UInt8(ascii: "\n"):
                continue
            case UInt8(ascii: "}"), UInt8(ascii: "]"):
                depth -= 1
                if !justOpened { newLine() } // Keeps {} and [] on one line.
                justOpened = false
                output.append(byte)
            default:
                if justOpened { newLine() }
                justOpened = false
                output.append(byte)
                switch byte {
                case UInt8(ascii: "\""): inString = true
                case UInt8(ascii: "{"), UInt8(ascii: "["):
                    depth += 1
                    justOpened = true
                case UInt8(ascii: ","): newLine()
                case UInt8(ascii: ":"): if indent != nil { output.append(UInt8(ascii: " ")) }
                default: break
                }
            }
        }
        return String(decoding: output, as: UTF8.self)
    }

    private static func validate(_ text: String) throws {
        do {
            _ = try JSONSerialization.jsonObject(with: Data(text.utf8), options: .fragmentsAllowed)
        } catch {
            let detail = (error as NSError).userInfo[NSDebugDescriptionErrorKey] as? String
            throw ToolError("Invalid JSON. \(detail ?? error.localizedDescription)")
        }
    }
}
