import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."
import "../atoms"

Item {
    id: root

    property string activeTab: "scan"
    property bool isBoxMode: false
    property bool isWhMode: false

    signal menuClicked()
    signal tabChanged(string tab)
    signal barcodeSubmitted(string code)
    signal boxToggled()
    signal whToggled()

    /// Enter у полі пошуку таблиці (фізична клавіша): Main вирішує — новий пошук чи наступний збіг.
    signal tableSearchEnterPressed(string query)
    /// Текст у полі пошуку змінився (для debounce-пошуку у Main).
    signal tableSearchTextEdited(string text)

    property string searchStatusLine: ""
    property bool searchStatusError: false

    z: Theme.zHeader

    implicitHeight: rootColumn.implicitHeight

    ColumnLayout {
        id: rootColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 0

        Item {
            id: chromeHost
            Layout.fillWidth: true
            implicitHeight: headerInner.implicitHeight + 36

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusMd
                layer.enabled: true
                layer.effect: ThemeElevatedShadow {
                    tier: "button"
                }
                color: root.isBoxMode || root.isWhMode ? "#c5ecd4" : Theme.chromeHeaderFill
                border.width: 1
                border.color: root.isBoxMode || root.isWhMode ? "#2f8f55" : Theme.chromeHeaderBorder
            }

            Item {
                id: headerModeWmLayer
                z: 0
                anchors.fill: parent
                clip: true
                visible: root.isBoxMode || root.isWhMode
                property string wmText: root.isBoxMode ? qsTr("Коробка") : qsTr("Склад")

                function pr(i, axis) {
                    var s = Theme.modeWatermarkSeed + i * 97 + axis * 131
                    var t = Math.sin(s * 0.01) * 43758.5453
                    return t - Math.floor(t)
                }

                Repeater {
                    model: (root.isBoxMode || root.isWhMode) ? Theme.modeWatermarkCount : 0
                    Text {
                        text: headerModeWmLayer.wmText
                        rotation: 0
                        x: 8 + headerModeWmLayer.pr(index, 0) * Math.max(0, headerModeWmLayer.width - 140)
                        y: 6 + headerModeWmLayer.pr(index, 1) * Math.max(0, headerModeWmLayer.height - 28)
                        font.family: Theme.fontUI
                        font.pixelSize: Theme.fontPx(2)
                        font.weight: Font.Black
                        color: Theme.primaryButton
                        opacity: 0.38
                        style: Text.Normal
                    }
                }
            }

            ColumnLayout {
                id: headerInner
                z: 1
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.topMargin: 18
                anchors.bottomMargin: 18
                spacing: 0

                Item {
                    id: topRow
                    Layout.fillWidth: true
                    implicitHeight: Math.max(buttonRow.height, centerRow.height)

                    RowLayout {
                        anchors.fill: parent
                        spacing: 0

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Row {
                                id: buttonRow
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8

                                ClayButton {
                                    text: "Меню"
                                    iconText: "☰"
                                    onClicked: root.menuClicked()
                                }

                                ClayButton {
                                    text: "Скан"
                                    active: root.activeTab === "scan"
                                    onClicked: root.tabChanged("scan")
                                }

                                ClayButton {
                                    text: "База"
                                    active: root.activeTab === "db"
                                    onClicked: root.tabChanged("db")
                                }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Row {
                                id: centerRow
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 10

                                Item {
                                    width: 132
                                    height: 36

                                    Text {
                                        id: searchStatusText
                                        anchors.fill: parent
                                        anchors.leftMargin: 2
                                        anchors.rightMargin: 4
                                        verticalAlignment: Text.AlignVCenter
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.WordWrap
                                        text: root.searchStatusLine
                                        color: root.searchStatusLine.length === 0 ? "transparent" : (root.searchStatusError ? Theme.errColor : Theme.okColor)
                                        font.family: Theme.fontUI
                                        font.pixelSize: Theme.fontPx(-1)
                                        font.weight: Font.DemiBold
                                        opacity: root.searchStatusLine.length === 0 ? 0 : 1
                                        Behavior on opacity {
                                            NumberAnimation {
                                                duration: 160
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                    }
                                }

                                ClayInput {
                                    id: scanInput
                                    width: 260
                                    placeholderText: "Штрихкод..."
                                    monospace: true
                                    placeholderItalic: true
                                    placeholderHorizontalAlignment: Text.AlignHCenter
                                    onAccepted: {
                                        root.barcodeSubmitted(scanInput.text)
                                        scanInput.clear()
                                    }
                                }

                                ClayInput {
                                    id: tableSearchInput
                                    width: 260
                                    placeholderText: "Пошук у таблиці…"
                                    monospace: true
                                    onTextEdited: function (t) {
                                        root.tableSearchTextEdited(t)
                                    }
                                    onAccepted: root.tableSearchEnterPressed(tableSearchInput.text)
                                }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Row {
                                id: rightGroup
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8

                                ClayButton {
                                    text: "Коробка"
                                    active: root.isBoxMode
                                    onClicked: root.boxToggled()
                                }

                                ClayButton {
                                    text: "Склад"
                                    active: root.isWhMode
                                    onClicked: root.whToggled()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    property alias tableSearchText: tableSearchInput.text

    function focusScan() {
        scanInput.forceActiveFocus()
    }

    function focusTableSearch() {
        tableSearchInput.forceActiveFocus()
    }

    function clearTableSearchField() {
        tableSearchInput.text = ""
    }
}
