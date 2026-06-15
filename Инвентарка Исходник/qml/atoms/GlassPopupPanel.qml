import QtQuick
import ".."

/// Фон попапа — та сама тінь, що й у головного хедера (`ThemeElevatedShadow`, tier button).
Item {
    id: root
    anchors.fill: parent

    readonly property int _r: Theme.radiusMd

    Rectangle {
        id: face
        anchors.fill: parent
        radius: _r
        color: Theme.surfaceCard
        border.width: 1
        border.color: Theme.chromePanelBorder
        layer.enabled: true
        layer.effect: ThemeElevatedShadow {
            tier: "button"
        }
    }

    Rectangle {
        z: 1
        anchors.left: face.left
        anchors.right: face.right
        anchors.top: face.top
        anchors.leftMargin: 1
        anchors.rightMargin: 1
        anchors.topMargin: 1
        height: 2
        radius: Math.max(1, _r - 2)
        color: Qt.rgba(1, 1, 1, 0.26)
    }
}
