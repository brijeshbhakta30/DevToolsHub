/// Which window is highlighted.
public struct SwitcherSelection: Equatable, Sendable {
    public private(set) var index: Int
    public private(set) var count: Int

    /// Starts on the previous window, so one quick press goes back and forth between two windows.
    public init(count: Int, startsWithCurrent: Bool) {
        self.count = count
        index = startsWithCurrent && count > 1 ? 1 : 0
    }

    /// Goes around at either end.
    public mutating func step(_ amount: Int) {
        guard count > 0 else { return }
        index = ((index + amount) % count + count) % count
    }

    /// Moves between rows, and stays put at the top and bottom.
    public mutating func stepRow(_ rows: Int, columns: Int) {
        let target = index + rows * columns
        if (0..<count).contains(target) {
            index = target
        } else if rows > 0, index / columns < (count - 1) / columns {
            index = count - 1 // The last row is shorter.
        }
    }

    public mutating func select(_ newIndex: Int) {
        if (0..<count).contains(newIndex) { index = newIndex }
    }

    public mutating func resize(to newCount: Int) {
        count = newCount
        index = max(0, min(index, newCount - 1))
    }
}
