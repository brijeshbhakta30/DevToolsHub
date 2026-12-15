import CoreGraphics

/// How big the switcher and its tiles are.
public struct SwitcherLayout: Equatable, Sendable {
    public static let spacing: CGFloat = 8
    public static let padding: CGFloat = 16

    public let tile: CGSize
    public let columns: Int
    public let size: CGSize

    /// Uses the largest tiles that fit. If even the smallest don't, the list scrolls.
    public init(count: Int, showsPreviews: Bool, available: CGSize) {
        let count = max(count, 1)
        let widths: [CGFloat] = showsPreviews ? [240, 200, 168, 140] : [140, 120]
        func layout(_ width: CGFloat) -> (tile: CGSize, columns: Int, height: CGFloat) {
            let tile = CGSize(width: width, height: (width * (showsPreviews ? 0.62 : 0.7)).rounded() + 40)
            let room = available.width - 2 * Self.padding + Self.spacing
            let columns = min(count, max(1, Int(room / (width + Self.spacing))))
            let rows = (count + columns - 1) / columns
            let height = CGFloat(rows) * (tile.height + Self.spacing) - Self.spacing + 2 * Self.padding
            return (tile, columns, height)
        }
        let options = widths.map(layout)
        let best = options.first { $0.height <= available.height } ?? options[options.count - 1]
        tile = best.tile
        columns = best.columns
        size = CGSize(
            width: CGFloat(columns) * (tile.width + Self.spacing) - Self.spacing + 2 * Self.padding,
            height: min(best.height, available.height))
    }
}
