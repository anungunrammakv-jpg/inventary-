import QtQuick
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import ".."

Item {
    id: root

    implicitWidth: btn.implicitWidth
    implicitHeight: btn.implicitHeight

    property alias text: btn.text
    property alias font: btn.font
    property alias padding: btn.padding
    property alias leftPadding: btn.leftPadding
    property alias rightPadding: btn.rightPadding

    property bool danger: false
    property bool primary: false
    property bool active: false
    property bool hero: false
    property string iconText: ""
    /// Логотип: велика іконка, щільна тінь знизу; hover/down як у кнопок Скан/База + magnet / pressScale.
    property string logoSource: ""

    signal clicked
    signal doubleClicked

    property real magnetX: 0
    property real magnetY: 0
    property real pressScale: 1

    Behavior on magnetX {
        SpringAnimation {
            spring: 2.6
            damping: 0.24
            epsilon: 0.05
        }
    }
    Behavior on magnetY {
        SpringAnimation {
            spring: 2.6
            damping: 0.24
            epsilon: 0.05
        }
    }
    Behavior on pressScale {
        SpringAnimation {
            spring: 5.5
            damping: 0.32
            epsilon: 0.004
        }
    }

    Button {
        id: btn
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        padding: root.logoSource.length > 0 ? 2 : 8
        leftPadding: root.logoSource.length > 0 ? 2 : 18
        rightPadding: root.logoSource.length > 0 ? 2 : 18
        implicitHeight: root.logoSource.length > 0 ? 84 : (hero ? 44 : 36)

        transform: [
            Scale {
                origin.x: btn.width / 2
                origin.y: btn.height / 2
                xScale: root.pressScale
                yScale: root.pressScale
            },
            Rotation {
                axis {
                    x: 1
                    y: 0
                    z: 0
                }
                angle: root.magnetY
                origin.x: btn.width / 2
                origin.y: btn.height / 2
            },
            Rotation {
                axis {
                    x: 0
                    y: 1
                    z: 0
                }
                angle: root.magnetX
                origin.x: btn.width / 2
                origin.y: btn.height / 2
            }
        ]

        onClicked: root.clicked()
        onDoubleClicked: root.doubleClicked()

        contentItem: Item {
            implicitWidth: root.logoSource.length > 0 ? 78 : label.implicitWidth
            implicitHeight: root.logoSource.length > 0 ? 78 : label.implicitHeight

            Text {
                id: label
                visible: root.logoSource.length === 0
                anchors.centerIn: parent
                text: root.iconText ? root.iconText + " " + btn.text : btn.text
                color: {
                    if (btn.down) return Theme.textOnAccent
                    if (root.primary || root.active) return Theme.textOnAccent
                    if (root.danger) return Theme.errColor
                    if (btn.hovered) return Theme.textBright
                    return Theme.textMain
                }
                font.family: Theme.fontUI
                font.pixelSize: {
                    if (hero) return Theme.fontPx(2)
                    if (btn.font.pixelSize > 0) return btn.font.pixelSize
                    return Theme.fontPx(1)
                }
                font.weight: hero ? Font.ExtraBold : Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                style: root.primary || root.active || root.danger ? Text.Normal : Text.Raised
                styleColor: "#8aab9c"
            }

            Item {
                id: logoShell
                visible: root.logoSource.length > 0
                anchors.centerIn: parent
                width: 78
                height: 78

                property real dropRadius: btn.down ? 12 : (btn.hovered ? 22 : 28)
                property real dropAlpha: btn.down ? 0.52 : (btn.hovered ? 0.44 : 0.48)
                property int dropSamples: Math.min(48, Math.max(16, Math.ceil(dropRadius * 2) + 1))

                Behavior on dropRadius {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on dropAlpha {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }

                Rectangle {
                    id: logoHoverPlate
                    z: 0
                    anchors.fill: parent
                    radius: Theme.radiusMd
                    color: Theme.buttonFaceHover
                    border.width: 1
                    border.color: Theme.buttonBorderHover
                    opacity: btn.hovered && !btn.down ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 100
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Rectangle {
                    id: logoDownPlate
                    z: 1
                    anchors.fill: parent
                    radius: Theme.radiusMd
                    color: Theme.primaryButton
                    border.width: 1
                    border.color: Theme.primaryButtonHover
                    opacity: btn.down ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 85
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Image {
                    id: logoImg
                    z: 2
                    anchors.fill: parent
                    anchors.margins: 6
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                    mipmap: true
                    source: root.logoSource
                    layer.enabled: root.logoSource.length > 0
                    layer.effect: DropShadow {
                        horizontalOffset: 0
                        verticalOffset: 9
                        radius: logoShell.dropRadius
                        spread: 0.2
                        samples: logoShell.dropSamples
                        color: Qt.rgba(0, 0, 0, logoShell.dropAlpha)
                        transparentBorder: true
                        cached: true
                    }
                }
            }
        }

        background: Item {
            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusMd
                visible: root.logoSource.length === 0
                layer.enabled: root.logoSource.length === 0
                layer.effect: ThemeElevatedShadow {
                    tier: "button"
                }
                color: {
                    if (btn.down)
                        return Theme.primaryButton
                    if (root.primary || root.active)
                        return btn.hovered ? Theme.primaryButtonHover : Theme.primaryButton
                    if (root.hero)
                        return btn.hovered ? Theme.buttonFaceHover : Theme.buttonFace
                    if (root.danger)
                        return btn.hovered ? Theme.buttonFaceHover : Theme.buttonFace
                    if (btn.hovered) return Theme.buttonFaceHover
                    return Theme.buttonFace
                }
                border.width: 1
                border.color: {
                    if (btn.down)
                        return Theme.primaryButtonHover
                    if (root.primary || root.active)
                        return btn.hovered ? Theme.buttonBorderHover : Theme.buttonBorder
                    if (root.hero)
                        return btn.hovered ? Theme.buttonBorderHover : Theme.borderSubtle
                    if (root.danger) return Theme.errColor
                    if (btn.hovered) return Theme.buttonBorderHover
                    return Theme.buttonBorder
                }
            }
        }
    }

    Connections {
        target: btn
        function onDownChanged() {
            root.pressScale = btn.down ? 0.93 : 1.0
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        cursorShape: Qt.PointingHandCursor
        z: 100
        onPositionChanged: function (mouse) {
            if (!root.enabled)
                return
            var cx = width * 0.5
            var cy = height * 0.5
            var nx = (mouse.x - cx) / Math.max(cx, 0.5)
            var ny = (mouse.y - cy) / Math.max(cy, 0.5)
            root.magnetX = Math.max(-12, Math.min(12, nx * 12))
            root.magnetY = Math.max(-12, Math.min(12, -ny * 12))
        }
        onExited: {
            root.magnetX = 0
            root.magnetY = 0
        }
    }
}
