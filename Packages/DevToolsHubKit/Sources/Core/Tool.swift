import Foundation

/// One entry in the sidebar.
public struct Tool: Identifiable, Hashable, Sendable {
    public enum Category: String, CaseIterable, Sendable {
        case developer = "Developer Tools"
        case productivity = "Productivity"
    }

    public let id: String
    public let name: String
    public let summary: String
    public let symbol: String
    public let category: Category
    public let keywords: [String]

    /// Every word typed must match the start of a word in the name or keywords.
    public func matches(_ query: String) -> Bool {
        let available = Self.words(([name] + keywords).joined(separator: " "))
        return Self.words(query).allSatisfy { term in available.contains { $0.hasPrefix(term) } }
    }

    private static func words(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }
}

extension Tool {
    public static let all: [Tool] = [
        Tool(id: "jwt", name: "JWT", summary: "Decode, verify and sign JSON Web Tokens.",
             symbol: "key.horizontal", category: .developer,
             keywords: ["token", "decode", "encode", "verify", "sign", "json web token"]),
        Tool(id: "base64", name: "Base64", summary: "Encode and decode text and files.",
             symbol: "arrow.left.arrow.right", category: .developer, keywords: ["encode", "decode", "b64"]),
        Tool(id: "uuid", name: "UUID", summary: "Generate one or many unique IDs.",
             symbol: "number", category: .developer, keywords: ["guid", "generate", "random", "id"]),
        Tool(id: "password", name: "Password", summary: "Generate secure random passwords.",
             symbol: "lock", category: .developer, keywords: ["generate", "random", "secret"]),
        Tool(id: "diff", name: "Diff", summary: "Compare two pieces of text.",
             symbol: "plus.forwardslash.minus", category: .developer,
             keywords: ["compare", "difference", "checker"]),
        Tool(id: "formatter", name: "Formatter",
             summary: "Format JSON, HTML, CSS, XML, YAML and TOML, and minify where it makes sense.",
             symbol: "curlybraces", category: .developer,
             keywords: ["json", "html", "css", "xml", "yaml", "yml", "toml", "minify", "beautify", "pretty", "validate"]),
        Tool(id: "clipboard", name: "Clipboard History", summary: "Find and paste things you copied earlier.",
             symbol: "doc.on.clipboard", category: .productivity, keywords: ["copy", "paste"]),
        Tool(id: "links", name: "Link Router", summary: "Open each link in the right browser and profile.",
             symbol: "arrow.triangle.branch", category: .productivity,
             keywords: ["browser", "default browser", "url", "profile", "chrome", "firefox", "safari", "open", "rules",
                        "redirect", "tracking"]),
        Tool(id: "awake", name: "Keep Awake", summary: "Stop your Mac from sleeping for a while.",
             symbol: "cup.and.saucer", category: .productivity,
             keywords: ["caffeinate", "amphetamine", "sleep", "screen", "display", "lock", "awake", "coffee"]),
        Tool(id: "windows", name: "Window Management", summary: "Arrange windows with keyboard shortcuts.",
             symbol: "rectangle.split.2x1", category: .productivity,
             keywords: ["snap", "resize", "halves", "tile", "move"]),
        Tool(id: "switcher", name: "Window Switcher", summary: "Switch between individual windows.",
             symbol: "macwindow.on.rectangle", category: .productivity, keywords: ["alt tab", "apps"]),
    ]
}
