import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."

Item {
    id: root

    property string label: ""
    property bool checked: false
    signal rowToggled(bool on)

    implicitHeight: rowLayout.implicitHeight + 4
    implicitWidth: rowLayout.implicitWidth + 12

    Rectangle {
        id: plate
        anchors.fill: parent
        radius: Theme.radiusSm
        color: Theme.surfaceControl
        border.width: 1
        border.color: Theme.borderSubtle
        layer.enabled: true
        layer.effect: ThemeElevatedShadow {
            tier: "button"
        }
    }

    RowLayout {
        id: rowLayout
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        anchors.topMargin: 2
        anchors.bottomMargin: 2
        spacing: 6

        CheckBox {
            id: cb
            Layout.alignment: Qt.AlignVCenter
            padding: 0
            topPadding: 0
            bottomPadding: 0
            leftPadding: 0
            rightPadding: 0
            checked: root.checked
            indicator: ShadowPopupCheckIndicator {
                compact: true
                castShadow: false
                checked: cb.checked
                highlighted: cb.hovered
            }
            onToggled: root.rowToggled(checked)
        }

        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            text: root.label
            color: Theme.textMain
            font.pixelSize: Theme.fontPx(-1)
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            maximumLineCount: 1
            verticalAlignment: Text.AlignVCenter
        }
    }
}
