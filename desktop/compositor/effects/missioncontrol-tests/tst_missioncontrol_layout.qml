// Unit tests for the Mission Control window layout (org.jadroos.missioncontrol/contents/ui/layout.js).
import QtQuick
import QtTest
import "../org.jadroos.missioncontrol/contents/ui/layout.js" as Layout

TestCase {
    name: "MissionControlLayout"

    readonly property var area: ({ x: 0, y: 100, width: 1000, height: 600 })

    function overlaps(a, b) {
        return a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height
    }
    function inside(r, box) {
        return r.x >= box.x - 0.01 && r.y >= box.y - 0.01
            && r.x + r.width <= box.x + box.width + 0.01 && r.y + r.height <= box.y + box.height + 0.01
    }
    function checkValid(windows, rects, gap) {
        compare(rects.length, windows.length)
        for (let i = 0; i < rects.length; i++) {
            verify(inside(rects[i], area), "window " + i + " inside the area")
            // Same shape, never larger than the window.
            fuzzyCompare(rects[i].width / rects[i].height, windows[i].width / windows[i].height, 0.001)
            verify(rects[i].width <= windows[i].width + 0.01)
            for (let j = i + 1; j < rects.length; j++) {
                const grown = { x: rects[i].x - gap / 2 + 0.01, y: rects[i].y - gap / 2 + 0.01,
                                width: rects[i].width + gap - 0.02, height: rects[i].height + gap - 0.02 }
                verify(!overlaps(grown, rects[j]), "windows " + i + " and " + j + " keep the gap")
            }
        }
    }

    function test_empty() {
        compare(Layout.arrange([], area, 20), [])
        compare(Layout.arrange([{ x: 0, y: 0, width: 10, height: 10 }], { x: 0, y: 0, width: 0, height: 10 }, 20), [])
    }

    function test_singleSmallWindowKeepsItsSize() {
        const rects = Layout.arrange([{ x: 700, y: 400, width: 300, height: 200 }], area, 20)
        // Never enlarged; centered in the area.
        compare(rects[0], { x: 350, y: 300, width: 300, height: 200 })
    }

    function test_singleLargeWindowShrinksToFit() {
        const rects = Layout.arrange([{ x: 0, y: 0, width: 2000, height: 1000 }], area, 20)
        compare(rects[0].width, 1000)
        compare(rects[0].height, 500)
        checkValid([{ x: 0, y: 0, width: 2000, height: 1000 }], rects, 20)
    }

    function test_twoSideBySideKeepLeftAndRight() {
        const windows = [{ x: 600, y: 100, width: 500, height: 400 }, { x: 0, y: 120, width: 500, height: 400 }]
        const rects = Layout.arrange(windows, area, 20)
        checkValid(windows, rects, 20)
        verify(rects[1].x < rects[0].x, "the left window stays on the left")
    }

    function test_stackedWindowsStayOnTopAndBelow() {
        // Many wide windows: two rows, the top ones on top.
        const windows = []
        for (let i = 0; i < 4; i++)
            windows.push({ x: (i % 2) * 400, y: i < 2 ? 0 : 500, width: 900, height: 300 })
        const rects = Layout.arrange(windows, area, 20)
        checkValid(windows, rects, 20)
        verify(rects[0].y < rects[2].y && rects[1].y < rects[3].y)
    }

    function test_identicalOverlappingWindowsAreSeparated() {
        // Cascaded windows on top of each other end up apart.
        const windows = []
        for (let i = 0; i < 7; i++)
            windows.push({ x: 100 + i * 10, y: 100 + i * 10, width: 640, height: 480 })
        checkValid(windows, Layout.arrange(windows, area, 24), 24)
    }

    function test_mixedSizesAndManyWindows() {
        const windows = []
        for (let i = 0; i < 13; i++)
            windows.push({ x: (i * 137) % 900, y: (i * 89) % 500, width: 200 + (i * 53) % 600, height: 150 + (i * 71) % 400 })
        const rects = Layout.arrange(windows, area, 16)
        checkValid(windows, rects, 16)
        // Windows keep their relative sizes (one scale for all).
        const s0 = rects[0].width / windows[0].width
        for (let i = 1; i < windows.length; i++)
            fuzzyCompare(rects[i].width / windows[i].width, s0, 0.0001)
    }

    function test_usesTheRowCountThatShowsWindowsLargest() {
        // Four equal 4:3 windows in a 16:9-ish area: two rows of two beat one row of four.
        const windows = []
        for (let i = 0; i < 4; i++)
            windows.push({ x: i * 10, y: i * 10, width: 800, height: 600 })
        const rects = Layout.arrange(windows, area, 20)
        const rowsUsed = new Set(rects.map(r => Math.round(r.y))).size
        compare(rowsUsed, 2)
    }

    function test_neighborByArrowKeys() {
        // 0 1
        // 2 3
        const rects = [{ x: 0, y: 0, width: 100, height: 100 }, { x: 200, y: 0, width: 100, height: 100 },
                       { x: 0, y: 200, width: 100, height: 100 }, { x: 200, y: 200, width: 100, height: 100 }]
        compare(Layout.neighbor(rects, 0, 1, 0), 1)
        compare(Layout.neighbor(rects, 0, 0, 1), 2)
        compare(Layout.neighbor(rects, 3, -1, 0), 2)
        compare(Layout.neighbor(rects, 3, 0, -1), 1)
        compare(Layout.neighbor(rects, 1, 1, 0), -1, "nothing further right")
        compare(Layout.neighbor(rects, -1, 1, 0), 0, "no selection yet: the first window")
        compare(Layout.neighbor([], -1, 1, 0), -1)
    }

    function test_neighborPrefersWindowsInLine() {
        // From 0 going right: 1 is in line, 2 is closer but far below.
        const rects = [{ x: 0, y: 0, width: 100, height: 100 }, { x: 400, y: 0, width: 100, height: 100 },
                       { x: 150, y: 300, width: 100, height: 100 }]
        compare(Layout.neighbor(rects, 0, 1, 0), 1)
    }
}
