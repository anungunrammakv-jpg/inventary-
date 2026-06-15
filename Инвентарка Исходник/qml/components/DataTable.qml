import QtQuick

import QtQuick.Controls

import QtQuick.Layouts

import ".."
import "../atoms"



Item {

    id: root



    property var tableModel

    property var columnWidths: []

    property var columnKeys: []

    property var hiddenColumns: []

    property var visibleModelIndices: []

    property string tableType: ""

    property var selectedRows: ({})

    property int highlightedRow: -1

    property real _savedContentY: 0

    property bool _restoreScrollPending: false


    signal cellClicked(int rowIndex, int colIndex, string cellText)

    signal cellDoubleClicked(int rowIndex, int colIndex, string cellText,

                             real cellX, real cellY, real cellW, real cellH)

    signal rowRightClicked(int rowIndex, real mouseX, real mouseY)

    signal diffHeaderClicked(real mouseX, real mouseY)

    signal headerRightClicked(int colIndex, real mouseX, real mouseY)

    signal cellEdited(int rowIndex, int colIndex, string newValue)

    signal selectionChanged()

    signal columnWidthsEdited(var widths)

    property alias horizontalFlick: hFlick

    /// false — рядок назв колонок ренериться зовні (наприклад під Header у Main); горизонтальний скрол лише в таблиці.
    property bool showColumnHeader: true

    /// Остання видима колонка — «Коментар»: розтягується на вільну ширину (після прихованих колонок тощо).
    readonly property bool stretchCommentLast: visibleModelIndices.length > 0
        && columnKeys[visibleModelIndices[visibleModelIndices.length - 1]] === "comment"

    readonly property real tableContentWidth: Math.max(hFlick.width, _naturalColumnsWidth())

    implicitHeight: columnLayout.implicitHeight

    implicitWidth: 320

    Timer {

        id: highlightTimer

        interval: 2500

        onTriggered: root.highlightedRow = -1

    }

    property real _tableVelX: 0

    function maxListContentY() {
        return Math.max(0, listView.contentHeight - listView.height)
    }

    function snapContentYToRows(y) {
        var rh = Theme.rowHeight
        var maxY = maxListContentY()
        var snapped = Math.round(y / rh) * rh
        return Math.max(0, Math.min(maxY, snapped))
    }

    function stopTableInertia() {
        tableInertiaTimer.running = false
        tableInertiaTimer.velX = 0
    }

    Timer {
        id: tableInertiaTimer
        interval: 16
        repeat: true
        property real velX: 0
        onTriggered: {
            var friction = 0.92
            var th = 0.48
            if (Math.abs(velX) >= th) {
                var maxX = Math.max(0, hFlick.contentWidth - hFlick.width)
                var nx = Math.max(0, Math.min(maxX, hFlick.contentX - velX))
                hFlick.contentX = nx
                if (nx <= 0 || nx >= maxX)
                    velX = 0
                else
                    velX *= friction
            } else {
                velX = 0
            }
            if (Math.abs(velX) < th) {
                running = false
            }
        }
    }

    Connections {

        target: tableModel

        function onModelAboutToBeReset() {

            root._savedContentY = listView.contentY

            root._restoreScrollPending = true

        }

        function onModelReset() {

            if (!root._restoreScrollPending)

                return

            root._restoreScrollPending = false

            Qt.callLater(function() {

                var maxY = Math.max(0, listView.contentHeight - listView.height)

                var y = Math.max(0, Math.min(root._savedContentY, maxY))

                listView.contentY = root.snapContentYToRows(y)

            })

        }

    }



    function scrollToRow(rowIndex) {

        listView.positionViewAtIndex(rowIndex, ListView.Center)

        highlightedRow = rowIndex

        highlightTimer.restart()

    }



    function _rebuildVisibleIndices() {
        var res = []
        for (var i = 0; i < columnKeys.length; i++) {
            if (hiddenColumns.indexOf(i) < 0)
                res.push(i)
        }
        visibleModelIndices = res
    }

    function _columnWidthForCol(modelCol) {
        if (columnKeys[modelCol] === "comment")
            return columnWidths[modelCol] || 160
        return columnWidths[modelCol] || 120
    }

    function _hitTestColumn(mx) {
        var cumX = 0
        var n = visibleModelIndices.length
        var stretch = root.stretchCommentLast
        for (var i = 0; i < n; i++) {
            var realCol = visibleModelIndices[i]
            var w
            if (stretch && columnKeys[realCol] === "comment" && i === n - 1)
                w = Math.max(8, root.tableContentWidth - cumX)
            else
                w = _columnWidthForCol(realCol)
            if (mx < cumX + w)
                return { col: realCol, left: cumX, width: w }
            cumX += w
        }
        if (n > 0) {
            var lastCol = visibleModelIndices[n - 1]
            var beforeLast = 0
            for (var j = 0; j < n - 1; j++)
                beforeLast += _columnWidthForCol(visibleModelIndices[j])
            var lw = stretch && columnKeys[lastCol] === "comment"
                ? Math.max(8, root.tableContentWidth - beforeLast)
                : _columnWidthForCol(lastCol)
            return { col: lastCol, left: Math.max(0, cumX - lw), width: lw }
        }
        return { col: 0, left: 0, width: 120 }
    }

    function _naturalColumnsWidth() {
        var s = 0
        for (var i = 0; i < visibleModelIndices.length; i++) {
            var c = visibleModelIndices[i]
            s += columnKeys[c] === "comment" ? (columnWidths[c] || 160) : (columnWidths[c] || 120)
        }
        return s
    }

    onColumnKeysChanged: _rebuildVisibleIndices()

    onHiddenColumnsChanged: _rebuildVisibleIndices()

    Component.onCompleted: _rebuildVisibleIndices()



    ColumnLayout {

        id: columnLayout

        anchors.fill: parent

        spacing: 0



        Item {

            id: bodySlot

            Layout.fillWidth: true

            Layout.fillHeight: true

            Layout.leftMargin: 16

            Layout.rightMargin: 16



            Rectangle {

                id: bodyPanel

                anchors.fill: parent

                radius: Theme.radiusMd

                color: "transparent"

                border.width: 0

                antialiasing: true

                clip: true



                ColumnLayout {

                    anchors.fill: parent

                    spacing: 0



                    Item {

                        id: tableHost

                        Layout.fillWidth: true

                        Layout.fillHeight: true

                        clip: true

                        RowLayout {

                            anchors.fill: parent

                            spacing: 0

                        Flickable {

                            id: hFlick

                            Layout.fillWidth: true

                            Layout.fillHeight: true

                            clip: true

                            /// Лише програмний/жест по рядках (rowMa). Інакше перетягування по шапці теж скролить hFlick.
                            interactive: false

                            flickableDirection: Flickable.HorizontalFlick

                            contentWidth: root.tableContentWidth

                            contentHeight: height

                            boundsBehavior: Flickable.StopAtBounds

                            onContentWidthChanged: {

                                var mx = Math.max(0, contentWidth - width)

                                if (contentX > mx)

                                    contentX = mx

                            }

                            onWidthChanged: {

                                var mx = Math.max(0, contentWidth - width)

                                if (contentX > mx)

                                    contentX = mx

                            }

                            Column {

                                id: tableColumn

                                width: root.tableContentWidth

                                spacing: 0

                                TableColumnHeaderRow {

                                    id: tableHeaderRow

                                    width: tableColumn.width

                                    visible: root.showColumnHeader

                                    height: root.showColumnHeader ? implicitHeight : 0

                                    tableModel: root.tableModel

                                    columnWidths: root.columnWidths

                                    columnKeys: root.columnKeys

                                    visibleModelIndices: root.visibleModelIndices

                                    tableType: root.tableType

                                    onHeaderRightClicked: function (col, x, y) {

                                        root.headerRightClicked(col, x, y)

                                    }

                                    onDiffHeaderClicked: function (x, y) {

                                        root.diffHeaderClicked(x, y)

                                    }

                                    onColumnWidthsEdited: function (widths) {

                                        root.columnWidthsEdited(widths)

                                    }

                                }

                                Item {

                                    id: listViewport

                                    width: tableColumn.width

                                    height: Math.max(0, hFlick.height - (root.showColumnHeader ? tableHeaderRow.height : 0))

                                    clip: true

                                    ListView {

                                        id: listView

                                        anchors.fill: parent

                                        model: tableModel

                                        clip: false

                                        boundsBehavior: Flickable.StopAtBounds

                                    interactive: true

                                    ScrollBar.vertical: tableVScroll

                                    delegate: Item {

                                id: rowSlot

                                required property int index

                                clip: false

                                width: listView.width

                                height: Theme.rowHeight



                                property int rowIndex: rowSlot.index

                                property bool _stripeEven: (rowIndex % 2) === 0

                                property int _rowDataStamp: 0

                                Connections {

                                    target: tableModel

                                    function onDataChanged(topLeft, bottomRight, roles) {

                                        var ri = rowSlot.index

                                        if (ri >= topLeft.row && ri <= bottomRight.row)

                                            rowSlot._rowDataStamp++

                                    }

                                }

                                Rectangle {

                                    id: rowBg

                                    anchors.left: parent.left

                                    anchors.right: parent.right

                                    anchors.top: parent.top

                                    anchors.topMargin: 0

                                    anchors.leftMargin: Theme.tableRowSideMargin

                                    anchors.rightMargin: Theme.tableRowSideMargin

                                    height: Theme.rowHeight

                                    radius: Theme.radiusSm

                                    border.width: 1

                                    border.color: Qt.rgba(0, 0, 0, 0.11)

                                    antialiasing: true

                                    color: {

                                        if (selectedRows[rowIndex])

                                            return Theme.tableRowSelected

                                        if (root.highlightedRow === rowIndex)

                                            return Theme.tableRowHighlight

                                        if (rowMa.containsMouse)

                                            return Theme.tableRowHover

                                        return _stripeEven ? Theme.tableRowA : Theme.tableRowB

                                    }



                                    Behavior on color {

                                        ColorAnimation { duration: 90; easing.type: Easing.OutCubic }

                                    }

                                }



                                Rectangle {

                                    z: 4

                                    anchors.left: rowBg.left

                                    anchors.top: rowBg.top

                                    width: 3

                                    height: Theme.rowHeight

                                    radius: 1

                                    color: Theme.accentNeon

                                    visible: !!root.selectedRows[rowIndex]

                                    opacity: 0.95

                                }



                                RowLayout {

                                    id: rowCells

                                    z: 2

                                    anchors.left: rowBg.left

                                    anchors.right: rowBg.right

                                    anchors.top: rowBg.top

                                    height: Theme.rowHeight

                                    spacing: 0

                                    clip: true



                                    Repeater {

                                        model: visibleModelIndices.length



                                        Item {

                                            required property int index

                                            property int modelCol: root.visibleModelIndices[index]

                                            property bool isCommentCol: columnKeys[modelCol] === "comment"

                                            property bool stretchComment: isCommentCol && index === root.visibleModelIndices.length - 1
                                                && root.stretchCommentLast

                                            implicitWidth: stretchComment ? (columnWidths[modelCol] || 160) : (columnWidths[modelCol] || (isCommentCol ? 160 : 120))

                                            implicitHeight: Theme.rowHeight

                                            Layout.fillWidth: stretchComment

                                            Layout.fillHeight: true

                                            Layout.preferredWidth: columnWidths[modelCol] || (isCommentCol ? 160 : 120)

                                            Layout.minimumWidth: stretchComment ? Math.max(40, columnWidths[modelCol] || 160) : 40

                                            Layout.maximumWidth: stretchComment ? 16777215 : (columnWidths[modelCol] || (isCommentCol ? 160 : 120))



                                            Rectangle {

                                                anchors.fill: parent

                                                color: "transparent"

                                                clip: true



                                                property string colKey: columnKeys[modelCol]

                                                property string cellValue: {

                                                    void rowSlot._rowDataStamp

                                                    var r = tableModel.data(tableModel.index(rowSlot.index, modelCol), Qt.DisplayRole)

                                                    return r !== undefined && r !== null ? r : ""

                                                }

                                                property bool isMono: ["time", "tdb", "partno", "barcode", "imei", "fact", "qty", "zibrano"].indexOf(colKey) >= 0

                                                property bool isCenterCol: ["tdb", "partno", "barcode", "imei", "fact", "qty", "zibrano", "diff"].indexOf(colKey) >= 0

                                                property bool isDiff: colKey === "diff"

                                                property string statusClass: {

                                                    void rowSlot._rowDataStamp

                                                    return tableModel ? (tableModel.data(tableModel.index(rowSlot.index, 0), Qt.UserRole) || "") : ""

                                                }



                                                Text {

                                                    anchors.fill: parent

                                                    anchors.leftMargin: 12

                                                    anchors.rightMargin: 12

                                                    verticalAlignment: Text.AlignVCenter

                                                    horizontalAlignment: parent.isCenterCol ? Text.AlignHCenter : Text.AlignLeft

                                                    text: parent.cellValue

                                                    font.family: parent.isMono ? Theme.fontMono : Theme.fontUI

                                                    font.pixelSize: Theme.fontPx(0)

                                                    font.weight: Font.Normal

                                                    color: {

                                                        if (parent.isDiff) {

                                                            if (parent.statusClass === "status-ok")

                                                                return Theme.okColor

                                                            if (parent.statusClass === "status-warn")

                                                                return Theme.warnColor

                                                            if (parent.statusClass === "status-err")

                                                                return Theme.errColor

                                                        }

                                                        return Theme.textMain

                                                    }

                                                    elide: Text.ElideRight

                                                    clip: true

                                                }

                                            }

                                            Rectangle {
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                anchors.right: parent.right
                                                width: 1
                                                z: 5
                                                color: Theme.tableColumnDivider
                                                visible: index < root.visibleModelIndices.length - 1
                                            }

                                        }

                                    }

                                    Item {
                                        visible: !root.stretchCommentLast
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        Layout.preferredWidth: 0
                                        Layout.fillHeight: true
                                        implicitHeight: Theme.rowHeight
                                    }

                                }



                                MouseArea {

                                    id: rowMa

                                    z: 3

                                    anchors.fill: parent

                                    hoverEnabled: true

                                    acceptedButtons: Qt.LeftButton | Qt.RightButton

                                    preventStealing: _panMode === 1

                                    /// Горизонтальна панорама таблиці. Вертикальний скролл тепер віддано стандартному ListView.
                                    property real _panStartGx: 0

                                    property real _panStartGy: 0

                                    property bool _panActive: false

                                    /// 0 — не визначено; 1 — гориз.; 2 — верт. жест віддаємо ListView.
                                    property int _panMode: 0

                                    property bool _didPan: false

                                    property real _panLastGx: 0

                                    property real _panLastGy: 0

                                    onPressed: function (mouse) {

                                        root.stopTableInertia()

                                        root._tableVelX = 0

                                        var gp0 = rowMa.mapToGlobal(Qt.point(mouse.x, mouse.y))

                                        _panStartGx = gp0.x

                                        _panStartGy = gp0.y

                                        _panLastGx = gp0.x

                                        _panLastGy = gp0.y

                                        _panActive = false

                                        _panMode = 0

                                        _didPan = false

                                    }

                                    onPositionChanged: function (mouse) {

                                        if (!pressed || !(mouse.buttons & Qt.LeftButton))

                                            return

                                        var gp = rowMa.mapToGlobal(Qt.point(mouse.x, mouse.y))

                                        var gdx = gp.x - _panLastGx

                                        var gdy = gp.y - _panLastGy

                                        _panLastGx = gp.x

                                        _panLastGy = gp.y

                                        /// Глобальні координати: локальні «стрибають» коли рухається contentX/contentY під курсором.
                                        var gadx = Math.abs(gp.x - _panStartGx)

                                        var gady = Math.abs(gp.y - _panStartGy)

                                        /// Пізніший старт — стабільніший вибір осі після дуги.
                                        var panSlop = 28

                                        /// Явно горизонтальний жест (вузький сектор біля осі X).
                                        var strongAxisRatio = 2.85

                                        if (!_panActive) {

                                            if (gadx < panSlop && gady < panSlop)

                                                return

                                            _panActive = true

                                            _didPan = true

                                            if (gadx >= gady * strongAxisRatio)

                                                _panMode = 1

                                            else if (gady >= gadx * strongAxisRatio)

                                                _panMode = 2

                                            else

                                                _panMode = gadx >= gady ? 1 : 2

                                        }

                                        if (_panMode === 1) {

                                            var maxX = Math.max(0, root.horizontalFlick.contentWidth - root.horizontalFlick.width)

                                            root.horizontalFlick.contentX = Math.max(0, Math.min(maxX, root.horizontalFlick.contentX - gdx))

                                            if (_panActive)

                                                root._tableVelX = root._tableVelX * 0.76 + gdx * 0.24

                                        }

                                    }

                                    onReleased: function (mouse) {

                                        var mode = _panMode

                                        var did = _didPan

                                        _panActive = false

                                        _panMode = 0

                                        var kick = 2.65

                                        var thr = 3.8

                                        if (did && mode === 1) {

                                            var kx = root._tableVelX * kick

                                            if (Math.abs(kx) > thr) {

                                                tableInertiaTimer.velX = kx

                                                tableInertiaTimer.running = true

                                            }

                                        }

                                        root._tableVelX = 0

                                    }

                                    onClicked: function (mouse) {

                                        if (_didPan) {

                                            _didPan = false

                                            return

                                        }

                                        if (mouse.button === Qt.RightButton) {

                                            var g = rowCells.mapToGlobal(0, 0)

                                            rowRightClicked(rowIndex, mouse.x + g.x, mouse.y + g.y)

                                            return

                                        }

                                        var hit = root._hitTestColumn(mouse.x - rowCells.x)

                                        var val = tableModel.data(tableModel.index(rowIndex, hit.col), Qt.DisplayRole) || ""

                                        cellClicked(rowIndex, hit.col, val)

                                    }

                                    onDoubleClicked: function (mouse) {

                                        if (_didPan)

                                            return

                                        var hit = root._hitTestColumn(mouse.x - rowCells.x)

                                        var val = tableModel.data(tableModel.index(rowIndex, hit.col), Qt.DisplayRole) || ""

                                        var cellGlobal = rowCells.mapToGlobal(hit.left, 0)

                                        var cellW = hit.width

                                        cellDoubleClicked(rowIndex, hit.col, val,

                                                          cellGlobal.x, cellGlobal.y, cellW, Theme.rowHeight)

                                    }

                                }

                                }

                            }

                                    Rectangle {

                                        z: 40

                                        enabled: false

                                        anchors.top: parent.top

                                        anchors.left: parent.left

                                        anchors.right: parent.right

                                        height: 20

                                        visible: listView.contentHeight > listView.height + 2 && listView.contentY > 1

                                        gradient: Gradient {

                                            GradientStop {

                                                position: 0.0

                                                color: Theme.bgFloor

                                            }

                                            GradientStop {

                                                position: 1.0

                                                color: "#00000000"

                                            }

                                        }

                                    }

                                    Rectangle {

                                        z: 40

                                        enabled: false

                                        anchors.bottom: parent.bottom

                                        anchors.left: parent.left

                                        anchors.right: parent.right

                                        height: 20

                                        visible: listView.contentHeight > listView.height + 2 && listView.contentY < listView.contentHeight - listView.height - 1

                                        gradient: Gradient {

                                            GradientStop {

                                                position: 0.0

                                                color: "#00000000"

                                            }

                                            GradientStop {

                                                position: 1.0

                                                color: Theme.bgFloor

                                            }

                                        }

                                    }

                                }

                        }

                        }

                        Item {

                            id: vScrollSlot

                            Layout.preferredWidth: 14

                            Layout.fillHeight: true

                            Layout.minimumWidth: 10

                            clip: true

                            ScrollBar {

                                id: tableVScroll

                                orientation: Qt.Vertical

                                anchors.top: parent.top

                                anchors.topMargin: root.showColumnHeader ? tableHeaderRow.height : 0

                                anchors.bottom: parent.bottom

                                anchors.right: parent.right

                                width: parent.width

                                policy: ScrollBar.AsNeeded

                            }

                        }

                        }

                        Item {

                            z: 6

                            anchors.fill: parent

                            visible: listView.count === 0

                            Text {

                                anchors.centerIn: parent

                                text: tableType === "scan" ? "Немає даних." : (tableType === "db" ? "Завантажте базу." : "Бібліотека порожня.")

                                color: Theme.textMuted

                                font.pixelSize: Theme.fontPx(1)

                                font.weight: Font.DemiBold

                            }

                        }

                    }

                }

            }

        }

    }

}

