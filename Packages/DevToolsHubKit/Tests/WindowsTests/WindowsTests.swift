import CoreGraphics
import Testing
@testable import Windows

@Suite struct WindowOrderTests {
    private func sort(
        _ onScreen: [CGWindowID], elsewhere: [CGWindowID] = [], tucked: [CGWindowID] = [],
        history: [CGWindowID] = [], current: CGWindowID? = nil
    ) -> [CGWindowID] {
        WindowOrder.sort(
            onScreen: onScreen, elsewhere: elsewhere, tucked: tucked, history: history, current: current)
    }

    @Test func visibleWindowsKeepTheirOrder() {
        #expect(sort([3, 1, 2], history: [1, 2, 3], current: 3) == [3, 1, 2])
    }

    @Test func goesBackToAWindowOnAnotherDesktop() {
        // 9 is full screen on another desktop and was in use just before 1.
        #expect(sort([1, 2], elsewhere: [8, 9], history: [1, 9, 2], current: 1) == [1, 9, 2, 8])
    }

    @Test func currentWindowComesFirst() {
        #expect(sort([1, 2, 3], elsewhere: [9], history: [9, 2], current: 2) == [2, 9, 1, 3])
    }

    @Test func minimizedWindowsComeLast() {
        #expect(sort([1], elsewhere: [2], tucked: [4, 5], history: [5, 1], current: 1) == [1, 2, 5, 4])
    }

    @Test func worksWithNothingOnScreen() {
        #expect(sort([], elsewhere: [2, 3], history: [3]) == [3, 2])
    }
}

@Suite struct SwitcherSelectionTests {
    @Test func startsOnThePreviousWindow() {
        #expect(SwitcherSelection(count: 3, startsWithCurrent: true).index == 1)
        #expect(SwitcherSelection(count: 3, startsWithCurrent: false).index == 0)
        #expect(SwitcherSelection(count: 1, startsWithCurrent: true).index == 0)
    }

    @Test func goesAroundAtTheEnds() {
        var selection = SwitcherSelection(count: 3, startsWithCurrent: false)
        selection.step(-1)
        #expect(selection.index == 2)
        selection.step(1)
        #expect(selection.index == 0)
        var empty = SwitcherSelection(count: 0, startsWithCurrent: false)
        empty.step(1)
        #expect(empty.index == 0)
    }

    @Test func movesBetweenRows() {
        // Three columns: 0 1 2 / 3 4
        var selection = SwitcherSelection(count: 5, startsWithCurrent: false)
        selection.select(2)
        selection.stepRow(1, columns: 3)
        #expect(selection.index == 4)
        selection.stepRow(1, columns: 3)
        #expect(selection.index == 4)
        selection.stepRow(-1, columns: 3)
        #expect(selection.index == 1)
        selection.stepRow(-1, columns: 3)
        #expect(selection.index == 1)
    }

    @Test func staysInRangeWhenWindowsClose() {
        var selection = SwitcherSelection(count: 3, startsWithCurrent: false)
        selection.select(2)
        selection.resize(to: 2)
        #expect(selection.index == 1)
        selection.resize(to: 0)
        #expect(selection.index == 0)
    }
}

@Suite struct SwitcherLayoutTests {
    private let screen = CGSize(width: 1300, height: 750)

    @Test func fewWindowsGetLargeTilesInOneRow() {
        let layout = SwitcherLayout(count: 3, showsPreviews: true, available: screen)
        #expect(layout.columns == 3)
        #expect(layout.tile.width == 240)
    }

    @Test(arguments: [1, 7, 20, 40, 300], [true, false])
    func alwaysFitsTheScreen(count: Int, showsPreviews: Bool) {
        let layout = SwitcherLayout(count: count, showsPreviews: showsPreviews, available: screen)
        #expect(layout.size.width <= screen.width)
        #expect(layout.size.height <= screen.height)
        #expect(layout.columns >= 1)
    }

    @Test func tilesShrinkToFitMoreWindows() {
        let layout = SwitcherLayout(count: 30, showsPreviews: true, available: screen)
        #expect(layout.tile.width < 240)
    }
}
