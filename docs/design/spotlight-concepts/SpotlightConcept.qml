pragma ComponentBehavior: Bound
// Static concept picture for docs/design/spotlight-ui.md. Not production code: nothing here
// searches, takes keys or opens anything. All content is sample data. See render.sh.
import QtQuick
import QtQuick.Window
import JadroOS.DesignSystem

Window {
    id: win

    readonly property var args: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    readonly property string scene: args[0]
    readonly property string out: args[2]
    readonly property bool split: scene === "split"
    readonly property var s: scenes[scene]

    readonly property var sample: [
        { head: "Top hit" },
        { icon: "F", name: "Firefox", sub: "App", hint: "Open", on: true, hue: "warning" },
        { head: "Apps" },
        { icon: "F", name: "Files", sub: "App", hue: "accent" },
        { icon: "F", name: "Font Viewer", sub: "App", hue: "success" },
        { head: "Settings" },
        { icon: "S", name: "Firewall", sub: "Settings", hue: "secondaryLabel" },
        { head: "Files" },
        { icon: "D", name: "Finance 2026.ods", sub: "Documents", hue: "success" }
    ]
    readonly property var scenes: ({
        empty: { q: "", tab: 0, rows: [] },
        results: { q: "fi", tab: 0, rows: sample },
        split: { q: "fi", tab: 0, rows: sample },
        contrast: { q: "fi", tab: 0, rows: sample },
        none: { q: "zzqx", tab: 0, rows: [], note: "No results for “zzqx”", sub: "Try another word, or press Ctrl+2 to ask ChatGPT." },
        error: { q: "fi", tab: 0, rows: [], note: "Search isn’t available right now", sub: "Apps in the Dock still work.", button: "Try Again" },
        handoff: { q: "Explain how a heat pump works", tab: 1, rows: [], mode: "Instant", note: "Copy your question, then paste it into ChatGPT",
                   sub: "Opens chatgpt.com. Nothing is sent until you send it there.", button: "Copy and Open ChatGPT", other: "Just Copy" }
    })

    width: 960
    height: 640
    visible: true
    color: Tokens.color.wallpaperDeep
    Component.onCompleted: {
        Tokens.dark = args[1] === "dark"
        Tokens.highContrast = scene === "contrast"
        grabTimer.start()
    }
    Timer {
        id: grabTimer
        interval: 500
        onTriggered: scenery.grabToImage(r => {
            if (!r.saveToFile(win.out))
                console.error("could not save", win.out)
            Qt.quit()
        })
    }

    component Surface: Item {
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent
            radius: Tokens.radius.large
            color: Tokens.material.popover
            border.width: Tokens.size.hairline
            border.color: Tokens.color.separator
        }
    }

    Rectangle {
        id: scenery
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Tokens.color.wallpaperGlowCool }
            GradientStop { position: 1; color: Tokens.color.wallpaperDeep }
        }

        Text {
            anchors { left: parent.left; bottom: parent.bottom; margins: Tokens.spacing.s }
            text: "Concept picture, sample data"
            color: Tokens.color.label
            font: Tokens.text.footnote.font
        }

        Item {
            id: panel
            width: 680
            height: col.height
            x: (parent.width - width) / 2
            y: 72
            Surface { visible: !win.split }

            Column {
                id: col
                width: parent.width
                spacing: win.split ? Tokens.spacing.xs : 0

                Item { // search field
                    width: parent.width
                    height: 56
                    Surface { visible: win.split }
                    Rectangle {
                        x: Tokens.spacing.m
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14; height: 14; radius: 7
                        color: "transparent"
                        border.width: 2
                        border.color: Tokens.color.secondaryLabel
                        Rectangle {
                            x: 11; y: 12; width: 7; height: 2; rotation: 45
                            color: Tokens.color.secondaryLabel
                        }
                    }
                    Rectangle { // the text cursor
                        x: Tokens.spacing.m + 34 + (win.s.q.length ? query.implicitWidth + 1 : -3)
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2; height: 26
                        color: Tokens.color.accent
                    }
                    Text {
                        id: query
                        x: Tokens.spacing.m + 34
                        anchors.verticalCenter: parent.verticalCenter
                        text: win.s.q.length ? win.s.q : win.s.tab === 1 ? "Ask ChatGPT" : "Search apps, settings and files"
                        color: win.s.q.length ? Tokens.color.label : Tokens.color.secondaryLabel
                        font: Tokens.text.title1.font
                    }
                }
                Item { // tabs
                    width: parent.width
                    height: 40
                    Surface { visible: win.split }
                    Row {
                        x: Tokens.spacing.s
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Tokens.spacing.xxs
                        Repeater {
                            model: ["General", "ChatGPT", "Claude", "Codex", "Claude Code", "Local"]
                            Rectangle {
                                id: tab
                                required property string modelData
                                required property int index
                                readonly property bool on: index === win.s.tab
                                width: tabText.implicitWidth + 2 * Tokens.spacing.s
                                height: Tokens.size.targetMinimum + 2
                                radius: height / 2
                                color: on ? Tokens.color.accent : "transparent"
                                Text {
                                    id: tabText
                                    anchors.centerIn: parent
                                    text: tab.modelData
                                    color: tab.on ? Tokens.color.accentForeground : Tokens.color.label
                                    font: tab.on ? Tokens.text.headline.font : Tokens.text.body.font
                                }
                            }
                        }
                    }
                    Text {
                        visible: win.s.mode !== undefined
                        anchors { right: parent.right; rightMargin: Tokens.spacing.m; verticalCenter: parent.verticalCenter }
                        text: (win.s.mode ?? "") + " ▾"
                        color: Tokens.color.label
                        font: Tokens.text.body.font
                    }
                }
                Item { // body
                    visible: win.s.rows.length > 0 || win.s.note !== undefined
                    width: parent.width
                    height: visible ? body.height + 2 * Tokens.spacing.xs : 0
                    Surface { visible: win.split }
                    Rectangle {
                        visible: !win.split
                        width: parent.width; height: Tokens.size.hairline
                        color: Tokens.color.separator
                    }
                    Column {
                        id: body
                        x: Tokens.spacing.xs
                        y: Tokens.spacing.xs
                        width: parent.width - 2 * Tokens.spacing.xs
                        Repeater {
                            model: win.s.rows
                            Rectangle {
                                id: row
                                required property var modelData
                                readonly property bool on: modelData.on === true
                                width: body.width
                                height: modelData.head ? 26 : 40
                                radius: Tokens.radius.medium
                                color: on ? Tokens.color.selection : "transparent"
                                Text {
                                    visible: row.modelData.head !== undefined
                                    x: Tokens.spacing.xs
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: row.modelData.head ?? ""
                                    color: Tokens.color.secondaryLabel
                                    font: Tokens.text.subheadline.font
                                }
                                Rectangle {
                                    visible: row.modelData.head === undefined
                                    x: Tokens.spacing.xs
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 28; height: 28; radius: Tokens.radius.small
                                    color: row.modelData.hue ? Tokens.color[row.modelData.hue] : "transparent"
                                    border.width: row.on ? 1 : 0
                                    border.color: Tokens.color.accentForeground
                                    Text {
                                        anchors.centerIn: parent
                                        text: row.modelData.icon ?? ""
                                        color: Tokens.color.contentBackground
                                        font: Tokens.text.headline.font
                                    }
                                }
                                Text {
                                    x: 48
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: row.modelData.name ?? ""
                                    color: row.on ? Tokens.color.accentForeground : Tokens.color.label
                                    font: Tokens.text.title3.font
                                }
                                Text {
                                    anchors { right: parent.right; rightMargin: Tokens.spacing.s; verticalCenter: parent.verticalCenter }
                                    text: row.modelData.hint ? row.modelData.sub + "   ↵ " + row.modelData.hint : row.modelData.sub ?? ""
                                    color: row.on ? Tokens.color.accentForeground : Tokens.color.secondaryLabel
                                    font: Tokens.text.callout.font
                                }
                            }
                        }
                        Column {
                            visible: win.s.note !== undefined
                            width: parent.width
                            topPadding: Tokens.spacing.l
                            bottomPadding: Tokens.spacing.l
                            spacing: Tokens.spacing.xs
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: win.s.note ?? ""
                                color: Tokens.color.label
                                font: Tokens.text.title3.font
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: win.s.sub ?? ""
                                color: Tokens.color.secondaryLabel
                                font: Tokens.text.callout.font
                            }
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                topPadding: Tokens.spacing.xs
                                spacing: Tokens.spacing.xs
                                Repeater {
                                    model: [win.s.other, win.s.button].filter(t => t !== undefined)
                                    Rectangle {
                                        id: btn
                                        required property string modelData
                                        readonly property bool main: modelData === win.s.button
                                        width: btnText.implicitWidth + 2 * Tokens.spacing.m
                                        height: 28
                                        radius: Tokens.radius.small
                                        color: main ? Tokens.color.accent : Tokens.color.controlFill
                                        Text {
                                            id: btnText
                                            anchors.centerIn: parent
                                            text: btn.modelData
                                            color: btn.main ? Tokens.color.accentForeground : Tokens.color.label
                                            font: Tokens.text.headline.font
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
