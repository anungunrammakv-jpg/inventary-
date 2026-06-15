import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../atoms"

Popup {
    id: root
    property real maxPopupWidth: (parent ? parent.width : 1200) * 0.38
    property real maxPopupHeight: (parent ? parent.height : 800) * 0.45
    width: Math.min(maxPopupWidth, Math.max(220, contentRoot.implicitWidth + leftPadding + rightPadding))
    height: Math.min(maxPopupHeight, contentRoot.implicitHeight + topPadding + bottomPadding)
    padding: 12
    closePolicy: Popup.CloseOnPressOutside | Popup.CloseOnEscape

    property var diffValues: []
    property var _snapshot: []
    property bool _applyOnClose: true
    readonly property int _listScrollGutter: 10
    /// Ширина плашок списку (як у `valuesCol`); кнопки не ширші за неї.
    readonly property real _plankTrackW: Math.max(0, contentRoot.width - _listScrollGutter)
    signal filterApplied(var selectedKeys)

    onOpened: {
        _snapshot = _clone(diffValues)
        _applyOnClose = true
    }
    onClosed: {
        if (_applyOnClose)
            _apply()
    }

    background: GlassPopupPanel {}

    contentItem: ColumnLayout {
        id: contentRoot
        spacing: 6

        Item {
            Layout.fillWidth: true
            implicitHeight: topBtnCol.implicitHeight
            ColumnLayout {
                id: topBtnCol
                spacing: 6
                width: root._plankTrackW
                anchors.horizontalCenter: parent.horizontalCenter
                ClayButton {
                    text: "Вибрати всі"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    padding: 4
                    leftPadding: 8
                    rightPadding: 8
                    font.pixelSize: Theme.fontPx(-1)
                    onClicked: _setAll(true)
                }
                ClayButton {
                    text: "Зняти всі"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    padding: 4
                    leftPadding: 8
                    rightPadding: 8
                    font.pixelSize: Theme.fontPx(-1)
                    onClicked: _setAll(false)
                }
            }
        }

        Flickable {
            id: listFlick
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(root.maxPopupHeight - 168, Math.max(64, valuesCol.implicitHeight + 4))
            contentWidth: width
            contentHeight: valuesCol.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }

            Column {
                id: valuesCol
                width: root._plankTrackW
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 3

                Repeater {
                    model: root.diffValues.length
                    ContextPopupListRow {
                        width: valuesCol.width
                        label: (root.diffValues[index] && root.diffValues[index].label !== undefined)
                            ? String(root.diffValues[index].label) : ""
                        checked: root.diffValues[index] ? !!root.diffValues[index].checked : false
                        onRowToggled: function (on) {
                            var arr = root.diffValues.slice()
                            var r = arr[index]
                            arr[index] = { key: r.key, label: r.label, checked: on }
                            root.diffValues = arr
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: root._plankTrackW
            height: 1
            color: Theme.borderSubtle
        }

        Item {
            Layout.fillWidth: true
            implicitHeight: bottomRow.implicitHeight
            RowLayout {
                id: bottomRow
                spacing: 6
                width: root._plankTrackW
                anchors.horizontalCenter: parent.horizontalCenter
                ClayButton {
                    text: "✖"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    padding: 4
                    leftPadding: 10
                    rightPadding: 10
                    font.pixelSize: Theme.fontPx(0)
                    onClicked: {
                        root.diffValues = _clone(_snapshot)
                        root._applyOnClose = false
                        root.close()
                    }
                }
                ClayButton {
                    text: "✔"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    primary: true
                    padding: 4
                    leftPadding: 10
                    rightPadding: 10
                    font.pixelSize: Theme.fontPx(0)
                    onClicked: {
                        root._applyOnClose = true
                        root.close()
                    }
                }
            }
        }
    }

    function _clone(values) {
        var s = values || []
        var r = []
        for (var i = 0; i < s.length; i++)
            r.push({ key: s[i].key, label: s[i].label, checked: s[i].checked })
        return r
    }

    function _setAll(val) {
        var arr = []
        for (var i = 0; i < root.diffValues.length; i++) {
            var r = root.diffValues[i]
            arr.push({ key: r.key, label: r.label, checked: val })
        }
        root.diffValues = arr
    }

    function _apply() {
        var keys = []
        for (var i = 0; i < diffValues.length; i++) {
            if (diffValues[i].checked)
                keys.push(diffValues[i].key)
        }
        filterApplied(keys)
    }
}
