import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import ".."

RowLayout {
    id: root

    property color previewColor: "#ffffff"
    signal colorChosen(color c)

    spacing: 10

    Rectangle {
        Layout.preferredWidth: 36
        Layout.preferredHeight: 36
        radius: Theme.radiusSm
        layer.enabled: true
        layer.effect: ThemeElevatedShadow {
            tier: "button"
        }
        color: root.previewColor
        border.width: 1
        border.color: Theme.glassRimLight

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: _openPicker()
        }
    }

    Rectangle {
        Layout.preferredHeight: 36
        Layout.minimumWidth: 100
        radius: Theme.radiusMd
        layer.enabled: true
        layer.effect: ThemeElevatedShadow {
            tier: "button"
        }
        color: Theme.surfaceControl
        border.width: 1
        border.color: palMa.containsMouse ? Theme.neonBorderHover : Theme.glassRimDark

        Text {
            anchors.centerIn: parent
            text: "Палітра…"
            color: Theme.textBright
            font.pixelSize: Theme.fontPx(0)
        }
        MouseArea {
            id: palMa
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onClicked: _openPicker()
        }
    }

    ColorDialog {
        id: dlg
        title: "Оберіть колір"
        selectedColor: root.previewColor
        onAccepted: root.colorChosen(selectedColor)
    }

    function _openPicker() {
        dlg.selectedColor = root.previewColor
        dlg.open()
    }
}
