import QtQuick
import ".."
import "../atoms"

Item {
    id: root

    property bool active: false
    property string originalText: ""
    property int editRow: -1
    property int editCol: -1
    property string _editType: ""

    signal editConfirmed(int row, int col, string value)
    signal editCancelled()

    visible: active
    z: Theme.zPopup + 1

    Rectangle {
        id: bg
        anchors.fill: parent
        z: 1
        radius: Theme.radiusSm
        layer.enabled: true
        layer.effect: ThemeElevatedShadow {
            tier: "input"
        }
        color: Theme.surfaceInput
        border.width: 1
        border.color: Theme.accentNeon
    }

    MouseArea {
        z: 2
        anchors.fill: parent
        onClicked: editInput.forceActiveFocus()
    }

    TextInput {
        id: editInput
        z: 3
        anchors.fill: parent
        anchors.margins: 6
        verticalAlignment: Text.AlignVCenter
        color: Theme.textBright
        font.family: Theme.fontUI
        font.pixelSize: Theme.fontPx(0)
        font.weight: Font.Normal
        selectByMouse: true
        clip: true

        Keys.onReturnPressed: _confirm()
        Keys.onEnterPressed: _confirm()
        Keys.onEscapePressed: _cancel()
        onActiveFocusChanged: {
            if (!activeFocus && root.active)
                _confirm()
        }
    }

    function open(row, col, text, x, y, cw, ch) {
        editRow = row
        editCol = col
        originalText = text
        editInput.text = text
        width = Math.max(120, cw)
        height = Math.max(Theme.rowHeight, ch)
        root.x = x
        root.y = y
        active = true
        Qt.callLater(function () {
            editInput.forceActiveFocus()
            editInput.selectAll()
        })
    }

    function finishFromOutsideClick() {
        if (active)
            _confirm()
    }

    function _confirm() {
        if (!active)
            return
        var v = editInput.text
        active = false
        editConfirmed(editRow, editCol, v)
    }

    function _cancel() {
        if (!active)
            return
        active = false
        editCancelled()
    }
}
