import QtQuick
import QtQuick.Controls
import ".."

Item {
    id: root

    property alias text: inputField.text
    property string placeholderText: ""
    property bool monospace: false
    property bool readOnly: false
    /** TextInput.Normal / TextInput.Password тощо — для поля пароля LAN. */
    property int echoMode: TextInput.Normal
    property bool placeholderItalic: false
    property int placeholderHorizontalAlignment: Text.AlignLeft
    property color placeholderTextColor: Theme.textMuted

    signal accepted()
    signal textEdited(string text)

    implicitWidth: 180
    implicitHeight: 36

    readonly property int inputPadding: 8
    readonly property int _fitFontPx: Math.max(11, Math.min(20, Math.round((height - 2 * inputPadding) * 0.52)))

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusMd
        color: Theme.surfaceInput
        border.width: 1
        border.color: Theme.borderSubtle
        layer.enabled: true
        layer.effect: ThemeElevatedShadow {
            tier: "button"
        }

        TextInput {
            id: inputField
            echoMode: root.echoMode
            anchors.fill: parent
            anchors.leftMargin: root.inputPadding
            anchors.rightMargin: root.inputPadding
            anchors.topMargin: root.inputPadding
            anchors.bottomMargin: root.inputPadding
            color: Theme.textMain
            selectionColor: Theme.accentNeon
            selectedTextColor: Theme.textOnAccent
            font.family: root.monospace ? Theme.fontMono : Theme.fontUI
            font.pixelSize: root._fitFontPx
            font.weight: Font.Normal
            clip: true
            readOnly: root.readOnly
            onTextChanged: root.textEdited(root.text)

            Text {
                anchors.fill: parent
                text: root.placeholderText
                color: root.placeholderTextColor
                font.pixelSize: inputField.font.pixelSize
                font.family: inputField.font.family
                font.weight: inputField.font.weight
                font.italic: root.placeholderItalic
                visible: !inputField.text && !inputField.activeFocus
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: root.placeholderHorizontalAlignment
            }

            Keys.onReturnPressed: root.accepted()
            Keys.onEnterPressed: root.accepted()
        }
    }

    function forceActiveFocus() {
        inputField.forceActiveFocus()
    }
    function selectAll() {
        inputField.selectAll()
    }
    function clear() {
        inputField.text = ""
    }
}
