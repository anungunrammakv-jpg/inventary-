import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../atoms"

Popup {
    id: root
    property real maxPopupWidth: (parent ? parent.width : 1200) * 0.5
    property real maxPopupHeight: (parent ? parent.height : 800) * 0.5
    width: Math.min(maxPopupWidth, Math.max(220, contentRoot.implicitWidth + leftPadding + rightPadding))
    height: Math.min(maxPopupHeight, contentRoot.implicitHeight + topPadding + bottomPadding)
    padding: 16
    closePolicy: Popup.CloseOnPressOutside | Popup.CloseOnEscape

    property var columnNames: []
    /// Паралельно columnNames: реальні індекси колонок у TableModel (якщо порожньо або довжина не збігається — використовується index рядка).
    property var columnModelIndices: []
    property var hiddenColumns: []
    readonly property int _listScrollGutter: 14
    signal columnVisibilityChanged(int colIndex, bool isVisible)

    background: GlassPopupPanel {}

    contentItem: ColumnLayout {
        id: contentRoot
        spacing: 8

        Flickable {
            id: listFlick
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(root.maxPopupHeight - 100, Math.max(72, valuesCol.implicitHeight + 4))
            contentWidth: width
            contentHeight: valuesCol.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }

            Column {
                id: valuesCol
                width: Math.max(0, listFlick.width - root._listScrollGutter)
                spacing: 3

                Repeater {
                    model: root.columnNames.length
                    ContextPopupListRow {
                        width: valuesCol.width
                        label: root.columnNames[index] || ""
                        readonly property int dataCol: (root.columnModelIndices.length === root.columnNames.length)
                                                         ? root.columnModelIndices[index]
                                                         : index
                        checked: root.hiddenColumns.indexOf(dataCol) < 0
                        onRowToggled: function (on) {
                            root.columnVisibilityChanged(dataCol, on)
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.borderSubtle
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ClayButton {
                text: "✖"
                padding: 4
                leftPadding: 10
                rightPadding: 10
                onClicked: root.close()
            }
            Item {
                Layout.fillWidth: true
            }
            ClayButton {
                text: "✔"
                padding: 4
                leftPadding: 10
                rightPadding: 10
                onClicked: root.close()
            }
        }
    }
}
