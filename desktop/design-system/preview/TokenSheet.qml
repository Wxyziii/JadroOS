// Visual check of the design tokens: swatches, type ramp, radii, materials, focus ring.
// Run: qml -I desktop/design-system/qml desktop/design-system/preview/TokenSheet.qml
// Toggle Tokens.dark / highContrast / reduceTransparency from a wrapper to see other appearances.
import QtQuick
import JadroOS.DesignSystem

Rectangle {
    id: sheet
    width: 760
    height: column.implicitHeight + 2 * Tokens.spacing.l
    color: Tokens.color.windowBackground

    readonly property var swatches: [
        "windowBackground", "contentBackground", "underPageBackground", "label", "secondaryLabel",
        "tertiaryLabel", "separator", "controlFill", "accent", "focusRing", "selection",
        "destructive", "warning", "success", "trafficClose", "trafficMinimize", "trafficZoom"
    ]
    readonly property var typeStyles: ["largeTitle", "title1", "title2", "title3", "headline",
                                       "body", "callout", "subheadline", "footnote", "caption"]

    component SectionTitle: Text {
        color: Tokens.color.secondaryLabel
        font: Tokens.text.headline.font
    }

    Column {
        id: column
        x: Tokens.spacing.l
        y: Tokens.spacing.l
        width: sheet.width - 2 * Tokens.spacing.l
        spacing: Tokens.spacing.m

        Text {
            text: "JadroOS tokens — " + (Tokens.dark ? "dark" : "light")
                  + (Tokens.highContrast ? ", high contrast" : "")
            color: Tokens.color.label
            font: Tokens.text.title1.font
        }

        SectionTitle { text: "Colors" }
        Flow {
            width: parent.width
            spacing: Tokens.spacing.xs
            Repeater {
                model: sheet.swatches
                delegate: Column {
                    id: swatch
                    required property string modelData
                    spacing: Tokens.spacing.xxs
                    width: 80
                    Rectangle {
                        width: swatch.width
                        height: 36
                        radius: Tokens.radius.small
                        color: Tokens.color[swatch.modelData]
                        border.width: Tokens.size.hairline
                        border.color: Tokens.color.separator
                    }
                    Text {
                        width: swatch.width
                        text: swatch.modelData
                        elide: Text.ElideRight
                        color: Tokens.color.secondaryLabel
                        font: Tokens.text.footnote.font
                    }
                }
            }
        }

        SectionTitle { text: "Type ramp (" + Tokens.fontFamily + ")" }
        Column {
            spacing: Tokens.spacing.xxs
            Repeater {
                model: sheet.typeStyles
                delegate: Text {
                    required property string modelData
                    text: modelData + " — The quick brown fox jumps over the lazy dog"
                    color: Tokens.color.label
                    font: Tokens.text[modelData].font
                    lineHeight: Tokens.text[modelData].lineHeight
                    lineHeightMode: Text.FixedHeight
                }
            }
        }

        SectionTitle { text: "Radii, materials, controls" }
        Row {
            spacing: Tokens.spacing.m
            Repeater {
                model: ["small", "medium", "large", "xlarge"]
                delegate: Rectangle {
                    required property string modelData
                    width: 72
                    height: 56
                    radius: Tokens.radius[modelData]
                    color: Tokens.color.contentBackground
                    border.width: Tokens.size.hairline
                    border.color: Tokens.color.separator
                    Text {
                        anchors.centerIn: parent
                        text: parent.modelData
                        color: Tokens.color.secondaryLabel
                        font: Tokens.text.footnote.font
                    }
                }
            }
            Rectangle {
                width: 200
                height: 56
                radius: Tokens.radius.large
                // Striped backdrop so material translucency is visible
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Tokens.color.accent }
                    GradientStop { position: 1; color: Tokens.color.success }
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: Tokens.spacing.xs
                    radius: Tokens.radius.medium
                    color: Tokens.material.dock
                    Text {
                        anchors.centerIn: parent
                        text: "material.dock"
                        color: Tokens.color.label
                        font: Tokens.text.callout.font
                    }
                }
            }
        }
        Row {
            spacing: Tokens.spacing.m
            Rectangle {
                width: 120
                height: Tokens.size.targetMinimum
                radius: Tokens.radius.small
                color: Tokens.color.accent
                Text {
                    anchors.centerIn: parent
                    text: "Default button"
                    color: Tokens.color.accentForeground
                    font: Tokens.text.body.font
                }
            }
            Item {
                width: 120 + 2 * Tokens.size.focusRingWidth
                height: Tokens.size.targetMinimum + 2 * Tokens.size.focusRingWidth
                Rectangle {
                    anchors.fill: parent
                    radius: Tokens.radius.small + Tokens.size.focusRingWidth
                    color: "transparent"
                    border.width: Tokens.size.focusRingWidth
                    border.color: Tokens.color.focusRing
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 120
                    height: Tokens.size.targetMinimum
                    radius: Tokens.radius.small
                    color: Tokens.color.controlFill
                    Text {
                        anchors.centerIn: parent
                        text: "Focused"
                        color: Tokens.color.label
                        font: Tokens.text.body.font
                    }
                }
            }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Tokens.size.trafficLightSpacing
                Repeater {
                    model: ["trafficClose", "trafficMinimize", "trafficZoom", "trafficInactive"]
                    delegate: Rectangle {
                        required property string modelData
                        width: Tokens.size.trafficLightDiameter
                        height: width
                        radius: width / 2
                        color: Tokens.color[modelData]
                    }
                }
            }
        }
    }
}
