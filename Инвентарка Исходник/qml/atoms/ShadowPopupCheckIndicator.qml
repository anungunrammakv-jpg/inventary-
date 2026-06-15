import QtQuick
import ".."

Item {
    id: root

    property bool checked: false
    property bool highlighted: false
    /// false — квадрат без власної тіні (тінь на зовнішній підкладці рядка)
    property bool castShadow: true
    /// Вужчий рядок у списках колонок / фільтра
    property bool compact: false

    readonly property int _face: compact ? 14 : 18
    readonly property int _pad: compact ? 4 : 10
    implicitWidth: _face + _pad * 2
    implicitHeight: _face + _pad * 2 + (compact ? 0 : 2)

    readonly property int _r: Theme.radiusSm

    Rectangle {
        id: face
        z: 2
        width: root._face
        height: root._face
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.compact ? 0 : -2
        radius: _r
        color: root.checked ? Theme.accentNeon : Theme.surfaceInput
        border.width: 1
        border.color: root.highlighted
            ? Theme.neonBorderHover
            : (root.checked ? Theme.accentNeon : Theme.borderSubtle)
        layer.enabled: root.castShadow
        layer.effect: ThemeElevatedShadow {
            tier: "button"
        }
    }

    Rectangle {
        z: 3
        anchors.fill: face
        anchors.margins: 1
        radius: Math.max(1, _r - 1)
        color: Qt.rgba(1, 1, 1, root.checked ? 0.14 : 0.35)
        border.width: 0
    }

    Text {
        z: 4
        anchors.centerIn: face
        text: "✓"
        color: "#0c0d0f"
        font.weight: Font.Black
        font.pixelSize: Theme.fontPx(-1)
        visible: root.checked
    }
}
