import QtQuick
import ".."

/// Випадкові написи поверх таблиці; події явно передаються вниз (панорама DataTable).
Item {
    id: root

    property bool boxMode: false
    property bool whMode: false

    visible: boxMode || whMode
    clip: true

    readonly property string wmLabel: boxMode ? qsTr("Коробка") : qsTr("Склад")

    function pr(i, axis) {
        var s = Theme.modeWatermarkSeed + i * 149 + axis * 211
        var t = Math.sin(s * 0.0077) * 43758.5453
        return t - Math.floor(t)
    }

    Repeater {
        model: (root.boxMode || root.whMode) ? Theme.modeWatermarkCount : 0
        Text {
            text: root.wmLabel
            rotation: 0
            x: 8 + root.pr(index, 0) * Math.max(0, root.width - 120)
            y: 8 + root.pr(index, 1) * Math.max(0, root.height - 28)
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontPx(2)
            font.weight: Font.Black
            color: root.boxMode ? "#127a52" : "#0d7a72"
            opacity: 0.32
            style: Text.Normal
        }
    }

    MouseArea {
        z: 1000
        anchors.fill: parent
        hoverEnabled: false
        propagateComposedEvents: true
        acceptedButtons: Qt.AllButtons
        onPressed: function (mouse) {
            mouse.accepted = false
        }
        onPositionChanged: function (mouse) {
            mouse.accepted = false
        }
        onReleased: function (mouse) {
            mouse.accepted = false
        }
        onClicked: function (mouse) {
            mouse.accepted = false
        }
        onDoubleClicked: function (mouse) {
            mouse.accepted = false
        }
    }
}
