// Qt Quick Test for the edge-drag snapping preview.
// Run: QT_QPA_PLATFORM=offscreen qmltestrunner -import desktop/design-system/qml -input desktop/compositor/outline/tests
import QtQuick
import QtTest
import JadroOS.DesignSystem
import ".."

Item {
    width: 1024
    height: 768

    OutlineView {
        id: view
        anchors.fill: parent
    }

    TestCase {
        name: "Outline"
        when: windowShown

        function cleanup() {
            view.animate = true
            view.duration = Tokens.motion.normal
            Tokens.dark = false
        }

        function test_showWithoutOriginJumpsToTarget() {
            view.show(Qt.rect(0, 24, 512, 680), Qt.rect(0, 0, 0, 0))
            compare(view.frame.x, 0)
            compare(view.frame.width, 512)
            compare(view.frame.height, 680)
        }

        function test_growsFromTheWindowWhenAnimating() {
            view.show(Qt.rect(0, 24, 512, 680), Qt.rect(300, 200, 400, 300))
            // Right after: still near the window's frame, then it settles on the target.
            verify(view.frame.x > 100, "starts at the window: " + view.frame.x)
            tryCompare(view.frame, "x", 0, 2000)
            tryCompare(view.frame, "width", 512, 2000)
        }

        function test_durationFollowsSpeed() {
            // outline.qml scales it by KDE's animation speed: slower takes longer.
            view.duration = Tokens.motion.normal * 8
            view.show(Qt.rect(0, 24, 512, 680), Qt.rect(300, 200, 400, 300))
            wait(Tokens.motion.normal * 2)
            verify(view.frame.x > 20, "still on its way: " + view.frame.x)
            tryCompare(view.frame, "x", 0, Tokens.motion.normal * 16)
        }

        function test_reduceMotionJumps() {
            view.animate = false
            view.show(Qt.rect(512, 24, 512, 680), Qt.rect(300, 200, 400, 300))
            compare(view.frame.x, 512, "no animation: straight to the target")
            compare(view.frame.width, 512)
        }

        function test_jumpNeverAnimates() {
            view.show(Qt.rect(0, 24, 512, 680), Qt.rect(0, 0, 0, 0))
            view.jump(Qt.rect(512, 24, 512, 680))
            compare(view.frame.x, 512)
        }

        function test_lookFromTokens() {
            compare(view.frame.radius, Tokens.radius.large)
            verify(view.frame.color.a > 0 && view.frame.color.a < 0.5, "translucent tint")
            verify(view.frame.border.color.a > view.frame.color.a, "edge stronger than the fill")
            const light = String(view.frame.color)
            Tokens.dark = true
            verify(!Qt.colorEqual(view.frame.color, light), "follows dark mode")
        }
    }
}
