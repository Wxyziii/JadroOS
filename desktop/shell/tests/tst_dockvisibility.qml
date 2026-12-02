import QtQuick
import QtTest
import ".."

Item {
    DockVisibility {
        id: v
        screenGeometry: Qt.rect(0, 0, 1024, 768)
        currentDesktop: "one"
        revealDelay: 40
        leaveDelay: 40
    }
    TestCase {
        name: "DockVisibility"

        function win(extra: var): var {
            return Object.assign({ fullScreen: false, maximized: false, minimized: false, onAllDesktops: false,
                desktops: ["one"], screen: Qt.rect(0, 0, 1024, 768) }, extra)
        }
        function init() {
            v.windows = []
            v.pointerInside = false
            v.keyboardActive = false
            wait(60)
        }
        function test_whenItHides_data() {
            return [
                { tag: "nothing open", w: [], hidden: false },
                { tag: "ordinary window", w: [win({})], hidden: false },
                { tag: "full screen", w: [win({ fullScreen: true })], hidden: true },
                { tag: "zoomed", w: [win({ maximized: true })], hidden: true },
                { tag: "behind another window", w: [win({}), win({ maximized: true })], hidden: true },
                { tag: "minimized", w: [win({ fullScreen: true, minimized: true })], hidden: false },
                { tag: "other space", w: [win({ fullScreen: true, desktops: ["two"] })], hidden: false },
                { tag: "all spaces", w: [win({ fullScreen: true, desktops: [], onAllDesktops: true })], hidden: true },
                { tag: "other screen", w: [win({ fullScreen: true, screen: Qt.rect(1024, 0, 1024, 768) })], hidden: false }
            ]
        }
        function test_whenItHides(data) {
            v.windows = data.w
            compare(v.hidden, data.hidden)
        }
        function test_edgeRevealsAfterAMoment() {
            v.windows = [win({ fullScreen: true })]
            v.pointerInside = true
            verify(v.hidden, "not at once")
            tryVerify(() => !v.hidden, 500)
            v.pointerInside = false
            verify(!v.hidden, "stays a moment")
            tryVerify(() => v.hidden, 500)
        }
        function test_brushingTheEdgeDoesNothing() {
            v.windows = [win({ fullScreen: true })]
            v.pointerInside = true
            v.pointerInside = false
            wait(100)
            verify(v.hidden)
        }
        function test_keyboardShowsIt() {
            v.windows = [win({ maximized: true })]
            v.keyboardActive = true
            verify(!v.hidden)
            v.keyboardActive = false
            verify(v.hidden)
        }
    }
}
