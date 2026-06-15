import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."

RowLayout {
    id: root
    Layout.fillWidth: true
    spacing: 12

    property string caption: ""
    property alias pathText: input.text
    signal browse()

    PopupBackedText {
        showPlate: false
        text: root.caption
        color: Theme.textMuted
        font.pixelSize: Theme.fontPx(0)
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignLeft
        verticalAlignment: Text.AlignVCenter
        Layout.preferredWidth: 96
        Layout.minimumWidth: 96
        Layout.maximumWidth: 96
        Layout.fillWidth: false
        Layout.alignment: Qt.AlignVCenter
    }
    ClayInput {
        id: input
        readOnly: true
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
    }
    ClayButton {
        text: "📂"
        Layout.alignment: Qt.AlignVCenter
        onClicked: root.browse()
    }
}
