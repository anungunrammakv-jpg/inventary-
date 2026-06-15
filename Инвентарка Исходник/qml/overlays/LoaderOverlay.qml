import QtQuick
import ".."

Rectangle {
    id: root
    anchors.fill: parent
    z: Theme.zLoader
    visible: opacity > 0
    color: Theme.scrimHeavy
    border.width: 0

    property bool active: false
    property string message: "Обробка даних..."

    opacity: active ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 300 } }

    MouseArea { anchors.fill: parent; enabled: root.active }

    Column {
        anchors.centerIn: parent
        spacing: 20

        Item {
            id: spinnerContainer
            width: 48; height: 48
            anchors.horizontalCenter: parent.horizontalCenter

            Rectangle {
                anchors.fill: parent
                radius: 24
                color: "transparent"
                border.width: 3
                border.color: Qt.rgba(Theme.accentNeon.r, Theme.accentNeon.g, Theme.accentNeon.b, 0.12)
            }

            Item {
                anchors.fill: parent
                clip: true

                Rectangle {
                    width: 24; height: 48
                    color: "transparent"
                    clip: true
                    Rectangle {
                        width: 48; height: 48
                        radius: 24
                        color: "transparent"
                        border.width: 3
                        border.color: Theme.accentNeon
                    }
                }
            }

            RotationAnimation on rotation {
                from: 0; to: 360
                duration: 800
                loops: Animation.Infinite
                running: root.active
            }
        }

        Text {
            text: root.message
            color: Theme.accentNeon
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontPx(1)
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }
}
