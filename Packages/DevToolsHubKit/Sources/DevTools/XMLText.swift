import Foundation

/// Changes only the whitespace between tags. Elements that contain text are copied as they are.
enum XMLText {
    static func format(_ text: String, indent: String) throws -> String {
        let (source, nodes) = try parse(text)
        var output = Bytes()
        func write(_ node: Node, depth: Int) {
            if !output.isEmpty { output.append(UInt8(ascii: "\n")) }
            for _ in 0..<depth { output.append(contentsOf: indent.utf8) }
            guard node.canRearrange else {
                output.append(contentsOf: node.kind == .element ? Bytes(source[node.range]) : node.content(in: source))
                return
            }
            output.append(contentsOf: source.tidyTag(node.openTag))
            for child in node.children where child.kind != .text { write(child, depth: depth + 1) }
            output.append(UInt8(ascii: "\n"))
            for _ in 0..<depth { output.append(contentsOf: indent.utf8) }
            output.append(contentsOf: source.tidyTag(node.closeTag))
        }
        for node in nodes where node.kind != .text { write(node, depth: 0) }
        return String(decoding: output, as: UTF8.self) + "\n"
    }

    static func minify(_ text: String) throws -> String {
        let (source, nodes) = try parse(text)
        var output = Bytes()
        func write(_ node: Node) {
            if node.kind == .comment { return }
            guard node.canRearrange else {
                output.append(contentsOf: node.kind == .element ? Bytes(source[node.range]) : node.content(in: source))
                return
            }
            output.append(contentsOf: source.tidyTag(node.openTag))
            for child in node.children where child.kind != .text { write(child) }
            output.append(contentsOf: source.tidyTag(node.closeTag))
        }
        for node in nodes where node.kind != .text { write(node) }
        return String(decoding: output, as: UTF8.self)
    }

    private final class Node {
        enum Kind { case element, emptyElement, comment, text, characterData, other }
        let kind: Kind
        var range: Range<Int>
        var openTag: Range<Int>
        var closeTag = 0..<0
        var children: [Node] = []
        var hasText = false
        var keepsSpace = false

        init(_ kind: Kind, _ range: Range<Int>) {
            self.kind = kind
            self.range = range
            openTag = range
        }

        var canRearrange: Bool {
            kind == .element && !hasText && !keepsSpace && children.contains { $0.kind != .text }
        }

        func content(in source: Bytes) -> Bytes {
            kind == .emptyElement ? source.tidyTag(range) : Bytes(source[range])
        }
    }

    private static func parse(_ text: String) throws -> (Bytes, [Node]) {
        try validate(text)
        let source = Bytes(text.utf8)
        let root = Node(.element, 0..<source.count)
        var open = [root]
        var index = 0
        while index < source.count {
            let start = index
            let kind: Node.Kind
            if source.has("<!--", at: index) {
                index = source.end(of: "-->", from: index + 4)
                kind = .comment
            } else if source.has("<![CDATA[", at: index) {
                index = source.end(of: "]]>", from: index)
                kind = .characterData
            } else if source.has("<?", at: index) {
                index = source.end(of: "?>", from: index)
                kind = .other
            } else if source.has("<!", at: index) {
                index = endOfDoctype(source, from: index)
                kind = .other
            } else if source.has("</", at: index) {
                index = source.endOfTag(from: index)
                guard open.count > 1 else { throw ToolError("Invalid XML.") }
                let node = open.removeLast()
                node.closeTag = start..<index
                node.range = node.range.lowerBound..<index
                continue
            } else if source[index] == UInt8(ascii: "<") {
                index = source.endOfTag(from: index)
                if !source.has("/>", at: index - 2) {
                    let node = Node(.element, start..<index)
                    let tag = String(decoding: source[start..<index], as: UTF8.self)
                    node.keepsSpace = tag.range(
                        of: #"\sxml:space\s*=\s*["']preserve["']"#, options: .regularExpression) != nil
                    open[open.count - 1].children.append(node)
                    open.append(node)
                    continue
                }
                kind = .emptyElement
            } else {
                while index < source.count, source[index] != UInt8(ascii: "<") { index += 1 }
                kind = .text
                if source[start..<index].contains(where: { !$0.isSpace }) { open[open.count - 1].hasText = true }
            }
            if kind == .characterData { open[open.count - 1].hasText = true }
            open[open.count - 1].children.append(Node(kind, start..<index))
        }
        return (source, root.children)
    }

    /// A DOCTYPE can contain its own declarations inside [ ].
    private static func endOfDoctype(_ source: Bytes, from start: Int) -> Int {
        var index = start
        var quote: UInt8?
        var brackets = 0
        while index < source.count {
            let byte = source[index]
            if let open = quote {
                if byte == open { quote = nil }
            } else if source.has("<!--", at: index) {
                index = source.end(of: "-->", from: index + 4)
                continue
            } else if byte.isQuote {
                quote = byte
            } else if byte == UInt8(ascii: "[") {
                brackets += 1
            } else if byte == UInt8(ascii: "]") {
                brackets -= 1
            } else if byte == UInt8(ascii: ">"), brackets <= 0 {
                return index + 1
            }
            index += 1
        }
        return index
    }

    private static func validate(_ text: String) throws {
        // The text is already decoded, so an encoding named in the first line no longer applies.
        // Blank it out, keeping its length so error positions stay right.
        var checked = text
        if text.hasPrefix("<?xml"), let end = text.range(of: "?>") {
            let declaration = text[..<end.upperBound].map { $0.isNewline ? String($0) : " " }.joined()
            checked = declaration + text[end.upperBound...]
        }
        let parser = XMLParser(data: Data(checked.utf8))
        guard !parser.parse() else { return }
        let reason = switch (parser.parserError as NSError?)?.code {
        case 4: "There’s no XML here."
        case 5: "The document ends too early."
        case 26: "It uses an entity that isn’t defined."
        case 76: "A closing tag doesn’t match its opening tag."
        default: "There’s a syntax mistake."
        }
        throw ToolError("Invalid XML near line \(parser.lineNumber), column \(parser.columnNumber). \(reason)")
    }
}
