// One app in the Dock: icon (growing with magnification), running dot, launching pulse,
// focus ring. Plain Qt Quick so it can be unit-tested.
import QtQuick
import JadroOS.DesignSystem

Item {
    id: item

    property string name
    property url iconSource
    property bool running: false
    property bool launching: false
    property real size: Tokens.size.dockIcon
    // Size changes animate only when the pointer leaves (tracking it is immediate).
    property bool animateSize: false
    // This icon is the keyboard-focused one (the Dock owns the actual focus).
    property bool keyboardFocus: false

    signal activated()

    width: size
    height: size
    activeFocusOnTab: false

    Accessible.role: Accessible.Button
    Accessible.name: running ? qsTr("%1, running").arg(name) : name
    Accessible.onPressAction: activated()

    Behavior on size {
        enabled: item.animateSize && !Tokens.reduceMotion
        NumberAnimation {
            duration: Tokens.motion.fast
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.motion.decelerate
        }
    }

    Image {
        id: icon
        objectName: "icon"
        anchors.fill: parent
        source: item.iconSource
        sourceSize: Qt.size(Tokens.size.dockIconMagnified, Tokens.size.dockIconMagnified)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        asynchronous: true
    }

    // Placeholder when an app has no icon: a rounded tile with its initial.
    Rectangle {
        objectName: "fallbackIcon"
        anchors.fill: parent
        anchors.margins: parent.width * 0.06
        visible: icon.status !== Image.Ready
        radius: width * 0.22
        color: Tokens.color.controlFillPressed
        Text {
            anchors.centerIn: parent
            text: item.name.length > 0 ? item.name.charAt(0).toUpperCase() : "?"
            color: Tokens.color.label
            font.family: Tokens.fontFamily
            font.pixelSize: parent.height * 0.45
            font.weight: Font.DemiBold
        }
    }

    Rectangle {
        id: focusRing
        objectName: "focusRing"
        anchors.fill: parent
        anchors.margins: -Tokens.size.focusRingWidth
        radius: Tokens.radius.medium + Tokens.size.focusRingWidth
        color: "transparent"
        border.width: Tokens.size.focusRingWidth
        border.color: Tokens.color.focusRing
        visible: item.keyboardFocus
    }

    // Running indicator just below the icon.
    Rectangle {
        id: dot
        objectName: "runningDot"
        width: 4
        height: 4
        radius: 2
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: (Tokens.spacing.xs - height) / 2 + 1
        color: Tokens.color.label
        visible: item.running || item.launching
        opacity: 0.85

        SequentialAnimation on opacity {
            running: item.launching && !Tokens.reduceMotion
            loops: Animation.Infinite
            alwaysRunToEnd: false
            NumberAnimation { to: 0.2; duration: Tokens.motion.slow * 2 }
            NumberAnimation { to: 0.85; duration: Tokens.motion.slow * 2 }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: item.activated()
    }
}
