import QtQuick
import QtTest
import ".."

TestCase {
    name: "Magnifier"

    Magnifier {
        id: m
        baseSize: 56
        maxSize: 96
        reach: 140
    }

    function init() {
        m.enabled = true
        m.pointerX = -1
    }

    function test_restWithoutPointer() {
        compare(m.sizeAt(100), 56)
    }

    function test_peakAtPointer() {
        m.pointerX = 200
        compare(m.sizeAt(200), 96)
    }

    function test_fallsOffAndStopsAtReach() {
        m.pointerX = 200
        const near = m.sizeAt(230), mid = m.sizeAt(270), far = m.sizeAt(340), beyond = m.sizeAt(600)
        verify(near > mid && mid > far, `${near} > ${mid} > ${far}`)
        compare(far, 56)
        compare(beyond, 56)
    }

    function test_symmetric() {
        m.pointerX = 200
        fuzzyCompare(m.sizeAt(170), m.sizeAt(230), 1e-9)
    }

    function test_disabled() {
        m.enabled = false
        m.pointerX = 200
        compare(m.sizeAt(200), 56)
    }
}
