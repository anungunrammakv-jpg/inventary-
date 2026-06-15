import QtQuick
import QtQuick.Layouts
import ".."
import "../atoms"

/// Кожна колонка — окрема плашка з тінню; відступи між плашками всередині ширини колонки (вирівнювання з тілом таблиці).
Item {
    id: headerRoot

    property var tableModel
    property var columnWidths: []
    property var columnKeys: []
    property var visibleModelIndices: []
    property string tableType: ""

    /// Відступ між сусідніми плашками (половина зліва + половина справа в слоті колонки)
    readonly property int _plankGap: 3

    signal headerRightClicked(int colIndex, real mouseX, real mouseY)
    signal diffHeaderClicked(real mouseX, real mouseY)
    signal columnWidthsEdited(var widths)

    implicitHeight: headerTrack.height
    implicitWidth: 320

    readonly property color _pastelA: "#ebebed"
    readonly property color _pastelB: "#e2e2e6"
    readonly property color _sepCol: "#c5c5cb"

    readonly property bool stretchCommentLast: visibleModelIndices.length > 0
        && columnKeys[visibleModelIndices[visibleModelIndices.length - 1]] === "comment"

    Item {
        id: headerTrack
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 44

        RowLayout {
            id: headerRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.tableRowSideMargin
            anchors.rightMargin: Theme.tableRowSideMargin
            anchors.top: parent.top
            spacing: 0
            height: parent.height
            clip: true

            Repeater {
                model: headerRoot.visibleModelIndices.length

                Item {
                    required property int index
                    property int modelCol: headerRoot.visibleModelIndices[index]
                    property bool isCommentCol: headerRoot.columnKeys[modelCol] === "comment"
                    property bool stretchComment: isCommentCol && index === headerRoot.visibleModelIndices.length - 1
                        && headerRoot.stretchCommentLast
                    readonly property color _plankFill: (index % 2 === 0) ? headerRoot._pastelA : headerRoot._pastelB

                    implicitWidth: stretchComment ? (headerRoot.columnWidths[modelCol] || 160) : (headerRoot.columnWidths[modelCol] || (isCommentCol ? 160 : 120))
                    implicitHeight: parent.height
                    Layout.fillWidth: stretchComment
                    Layout.fillHeight: true
                    Layout.preferredWidth: headerRoot.columnWidths[modelCol] || (isCommentCol ? 160 : 120)
                    Layout.minimumWidth: stretchComment ? Math.max(40, headerRoot.columnWidths[modelCol] || 160) : 40
                    Layout.maximumWidth: stretchComment ? 16777215 : (headerRoot.columnWidths[modelCol] || (isCommentCol ? 160 : 120))

                    Rectangle {
                        id: plank
                        anchors.fill: parent
                        anchors.leftMargin: headerRoot._plankGap
                        anchors.rightMargin: headerRoot._plankGap
                        anchors.topMargin: 2
                        anchors.bottomMargin: 2
                        radius: Theme.radiusSm
                        color: parent._plankFill
                        border.width: 1
                        border.color: headerRoot._sepCol
                        layer.enabled: true
                        layer.effect: ThemeElevatedShadow {
                            tier: "button"
                        }

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            text: headerRoot.tableModel ? headerRoot.tableModel.headerData(modelCol, Qt.Horizontal) : ""
                            color: headerMa.containsMouse ? Theme.primaryButtonHover : Theme.primaryButton
                            font.pixelSize: 17
                            font.weight: Font.Bold
                            font.family: Theme.fontUI
                            font.letterSpacing: 1.5
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            clip: true
                            style: Text.Raised
                            styleColor: headerMa.containsMouse ? "#a8dfc0" : "#8bcbab"
                            Behavior on color {
                                ColorAnimation {
                                    duration: 90
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        MouseArea {
                            id: headerMa
                            anchors.fill: parent
                            anchors.rightMargin: 4
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: function (mouse) {
                                var g = plank.mapToGlobal(0, 0)
                                if (mouse.button === Qt.RightButton) {
                                    headerRoot.headerRightClicked(modelCol, g.x, g.y + headerRoot.height)
                                } else if (headerRoot.columnKeys[modelCol] === "diff") {
                                    headerRoot.diffHeaderClicked(g.x, g.y + headerRoot.height)
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        width: 1
                        z: 5
                        color: Theme.tableColumnDivider
                        visible: index < headerRoot.visibleModelIndices.length - 1
                    }

                    MouseArea {
                        id: resizeMa
                        z: 2
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 6
                        hoverEnabled: true
                        enabled: true
                        cursorShape: Qt.SplitHCursor
                        property real startX: 0
                        property real startWidth: 0
                        onPressed: function (mouse) {
                            startX = mapToGlobal(mouse.x, 0).x
                            var colIdx = parent.modelCol
                            startWidth = headerRoot.columnWidths[colIdx] || (parent.isCommentCol ? 160 : 120)
                        }
                        onPositionChanged: function (mouse) {
                            if (pressed) {
                                var globalX = mapToGlobal(mouse.x, 0).x
                                var delta = globalX - startX
                                var newWidth = Math.max(50, startWidth + delta)
                                var arr = headerRoot.columnWidths.slice()
                                var colIdx = parent.modelCol
                                arr[colIdx] = newWidth
                                headerRoot.columnWidthsEdited(arr)
                            }
                        }
                    }
                }
            }

            /// Зайва ширина, якщо остання колонка не «Коментар» (інакше коментар сам заповнює рядок)
            Item {
                visible: !headerRoot.stretchCommentLast
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 0
                Layout.fillHeight: true
                implicitHeight: headerRow.height
            }
        }
    }
}
