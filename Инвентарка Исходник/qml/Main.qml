import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

import "components"
import "atoms"
import "overlays"

ApplicationWindow {
    id: root
    visible: true
    width: 1200
    height: 800
    minimumWidth: 1200
    minimumHeight: 800
    title: "KvShop Inventory"
    color: Theme.bgFloor

    Timer {
        id: tableSearchDebounce
        interval: 250
        repeat: false
        property string pending: ""
        onTriggered: root._runTableSearchFromField(pending)
    }

    Timer {
        id: cellCopyDelayTimer
        interval: 350
        repeat: false
        onTriggered: serverHost.copyTextToClipboard(root._pendingCellCopyText)
    }

    property string _pendingCellCopyText: ""

    Connections {
        target: root
        ignoreUnknownSignals: true
        function onActiveTabChanged() {
            var q = String(header.tableSearchText).trim()
            if (!q.length)
                return
            tableSearchDebounce.stop()
            root._runTableSearchFromField(q)
        }
    }

    background: Item {
        Rectangle {
            anchors.fill: parent
            color: Theme.bgFloor
        }
        Image {
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            mipmap: true
            source: Theme.bgImageUrlString
            visible: Theme.bgImagePath.length > 0
        }
        Rectangle {
            anchors.fill: parent
            color: Theme.bgFloor
            opacity: Theme.bgImageOverlayOpacity
            visible: Theme.bgImagePath.length > 0
        }
    }

    property string activeTab: "scan"
    property var scanSelection: ({})
    property var dbSelection: ({})
    property bool sidebarOpen: false

    property var scanColumnWidths: [100, 720, 100, 130, 120, 160, 80, 100, 90, 100, 160]
    property var dbColumnWidths: [950, 100, 130, 120, 160, 80, 90, 100, 160]
    property var hiddenScanCols: []
    property var hiddenDbCols: []
    property string _popupTableType: ""

    /* Режими коробка/склад: не біндити modeCtrl.is* у дочірніх — QML тягне залежність і при null/teardown падає. */
    property bool headerBoxMode: false
    property bool headerWhMode: false

    property var _searchMatchRows: []
    property int _searchMatchCursor: 0
    property string _searchStatusLine: ""
    property bool _searchStatusError: false
    property string _lastSearchQuery: ""

    function _clearSearchMatchesOnly() {
        root._searchMatchRows = []
        root._searchMatchCursor = 0
        root._searchStatusLine = ""
        root._searchStatusError = false
        root._lastSearchQuery = ""
    }

    function _clearTableSearchState() {
        root._clearSearchMatchesOnly()
        header.clearTableSearchField()
    }

    function _runTableSearchFromField(qRaw) {
        var q = String(qRaw).trim()
        if (!q.length) {
            root._clearSearchMatchesOnly()
            return
        }
        root._lastSearchQuery = q
        searchCtrl.search(root.activeTab, q)
    }

    function _fileUrlToPath(fileUrl) {
        var path = fileUrl.toString().replace("file:///", "")
        try {
            path = decodeURIComponent(path)
        } catch (e) {}
        return path
    }

    function _applySearchMatches(matches) {
        var out = []
        if (matches !== undefined && matches !== null) {
            var len = matches.length
            for (var i = 0; i < len; i++)
                out.push(matches[i])
        }
        root._searchMatchRows = out
        root._searchMatchCursor = 0
        if (out.length === 0) {
            root._searchStatusLine = ""
            root._searchStatusError = false
            return
        }
        root._searchStatusError = false
        var n = out.length
        root._searchStatusLine = n === 1 ? "1 збіг" : (n + " збігів")
        if (activeTab === "scan")
            scanTable.scrollToRow(out[0])
        else if (activeTab === "db")
            dbTable.scrollToRow(out[0])
    }

    function _setSearchNoMatches() {
        root._searchMatchRows = []
        root._searchMatchCursor = 0
        root._searchStatusLine = "Нічого не знайдено"
        root._searchStatusError = true
    }

    function _cycleSearchMatch() {
        var rows = root._searchMatchRows
        if (!rows || rows.length === 0)
            return
        root._searchMatchCursor = (root._searchMatchCursor + 1) % rows.length
        var r = rows[root._searchMatchCursor]
        if (activeTab === "scan")
            scanTable.scrollToRow(r)
        else if (activeTab === "db")
            dbTable.scrollToRow(r)
    }

    function _syncModeFromController() {
        if (modeCtrl) {
            headerBoxMode = modeCtrl.isBoxMode
            headerWhMode = modeCtrl.isWhMode
        } else {
            headerBoxMode = false
            headerWhMode = false
        }
    }

    Connections {
        target: modeCtrl
        ignoreUnknownSignals: true
        function onModeChanged() { root._syncModeFromController() }
    }

    Rectangle {
        anchors.fill: parent
        z: Theme.zOverlay
        color: Theme.scrimLight
        visible: sidebarOpen
        MouseArea {
            anchors.fill: parent
            onClicked: sidebarOpen = false
        }
    }

    Sidebar {
        id: sidebar
        isOpen: sidebarOpen
        onCloseRequested: sidebarOpen = false
        onLoadDatabaseClicked: {
            sidebarOpen = false
            openFileDialog.nameFilters = ["Text files (*.txt)", "All files (*)"]
            openFileDialog.fileMode = FileDialog.OpenFile
            openFileDialog.currentAction = "loadDatabase"
            openFileDialog.open()
        }
        onBuildFileClicked: {
            sidebarOpen = false
            dialogBuild.open()
        }
        onInvoiceClicked: {
            sidebarOpen = false
            dialogInvoice.open()
        }
        onExportExcelClicked: {
            sidebarOpen = false
            saveFileDialog.nameFilters = ["Excel files (*.xlsx)"]
            saveFileDialog.currentAction = "exportExcel"
            saveFileDialog.open()
        }
        onClearClicked: {
            sidebarOpen = false
            clearConfirmDialog.open()
        }
        onSettingsClicked: {
            sidebarOpen = false
            dialogSettings.open()
        }
        onListenUrlCopied: toastManager.show("Адресу скопійовано", false)
        onLanPasswordSaved: toastManager.show("Пароль збережено", false)
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Header {
            id: header
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.topMargin: 16
            activeTab: root.activeTab
            isBoxMode: root.headerBoxMode
            isWhMode: root.headerWhMode
            searchStatusLine: root._searchStatusLine
            searchStatusError: root._searchStatusError
            onMenuClicked: sidebarOpen = true
            onTabChanged: function(tab) { root.activeTab = tab }
            onBarcodeSubmitted: function(code) {
                if (code.trim()) {
                    loaderOverlay.active = true
                    loaderOverlay.message = "Сканування..."
                    scanCtrl.processBarcode(code.trim())
                }
            }
            onBoxToggled: {
                if (!modeCtrl)
                    return
                if (modeCtrl.isBoxMode)
                    modeCtrl.setMode(false, modeCtrl.isWhMode)
                else
                    modeCtrl.setMode(true, false)
            }
            onWhToggled: {
                if (!modeCtrl)
                    return
                if (modeCtrl.isWhMode)
                    modeCtrl.setMode(modeCtrl.isBoxMode, false)
                else
                    modeCtrl.setMode(false, true)
            }
            onTableSearchEnterPressed: function(query) {
                var q = String(query).trim()
                if (!q.length) {
                    root._clearTableSearchState()
                    return
                }
                if (q === root._lastSearchQuery && root._searchMatchRows.length > 0) {
                    root._cycleSearchMatch()
                    return
                }
                tableSearchDebounce.stop()
                root._runTableSearchFromField(q)
            }
            onTableSearchTextEdited: function(text) {
                tableSearchDebounce.pending = text
                tableSearchDebounce.restart()
            }
        }

        Item { Layout.preferredHeight: 12 }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            StackLayout {
                id: pages
                anchors.fill: parent
                currentIndex: root.activeTab === "scan" ? 0 : 1

                Item {
                    ModeWatermarkLayer {
                        anchors.fill: parent
                        z: 2
                        boxMode: root.headerBoxMode
                        whMode: root.headerWhMode
                    }
                    Item {
                        id: scanPageInner
                        z: 1
                        anchors.fill: parent
                Flickable {
                    id: scanColumnHeaderFlick
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: scanColumnHeaders.implicitHeight
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    clip: true
                    interactive: false
                    flickableDirection: Flickable.HorizontalFlick
                    contentWidth: scanTable.tableContentWidth
                    contentHeight: height
                    contentX: scanTable.horizontalFlick.contentX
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

                    TableColumnHeaderRow {
                        id: scanColumnHeaders
                        x: 0
                        y: 0
                        width: Math.max(scanColumnHeaderFlick.width, scanTable.tableContentWidth)
                        height: implicitHeight
                        tableModel: scanModel
                        columnWidths: root.scanColumnWidths
                        columnKeys: ["time", "name", "tdb", "partno", "imei", "barcode", "fact", "qty", "zibrano", "diff", "comment"]
                        visibleModelIndices: scanTable.visibleModelIndices
                        tableType: "scan"
                        onHeaderRightClicked: function (col, x, y) {
                            _openColumnPopup("scan", x, y)
                        }
                        onDiffHeaderClicked: function (x, y) {
                            _openDiffFilter("scan", x, y)
                        }
                        onColumnWidthsEdited: function (widths) {
                            root.scanColumnWidths = widths
                            root._saveTableLayout()
                        }
                    }
                }

                DataTable {
                    id: scanTable
                    anchors.top: scanColumnHeaderFlick.bottom
                    anchors.topMargin: 8
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    showColumnHeader: false
                    tableModel: scanModel
                    tableType: "scan"
                    columnKeys: ["time", "name", "tdb", "partno", "imei", "barcode", "fact", "qty", "zibrano", "diff", "comment"]
                    columnWidths: root.scanColumnWidths
                    hiddenColumns: root.hiddenScanCols
                    selectedRows: root.scanSelection
                    onColumnWidthsEdited: function (widths) {
                        root.scanColumnWidths = widths
                        root._saveTableLayout()
                    }
                    onCellClicked: function (row, col, text) {
                        _handleCellClick("scan", row, col, text)
                    }
                    onCellDoubleClicked: function (row, col, text, cx, cy, cw, ch) {
                        _handleCellEdit("scan", row, col, text, cx, cy, cw, ch)
                    }
                    onRowRightClicked: function (row, mx, my) {
                        _handleRightClick("scan", row, mx, my)
                    }
                    onDiffHeaderClicked: function (mx, my) {
                        _openDiffFilter("scan", mx, my)
                    }
                    onHeaderRightClicked: function (col, mx, my) {
                        _openColumnPopup("scan", mx, my)
                    }
                }
                    }
            }

            Item {
                    ModeWatermarkLayer {
                        anchors.fill: parent
                        z: 2
                        boxMode: root.headerBoxMode
                        whMode: root.headerWhMode
                    }
                    Item {
                        id: dbPageInner
                        z: 1
                        anchors.fill: parent
                Flickable {
                    id: dbColumnHeaderFlick
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: dbColumnHeaders.implicitHeight
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    clip: true
                    interactive: false
                    flickableDirection: Flickable.HorizontalFlick
                    contentWidth: dbTable.tableContentWidth
                    contentHeight: height
                    contentX: dbTable.horizontalFlick.contentX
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

                    TableColumnHeaderRow {
                        id: dbColumnHeaders
                        x: 0
                        y: 0
                        width: Math.max(dbColumnHeaderFlick.width, dbTable.tableContentWidth)
                        height: implicitHeight
                        tableModel: dbModel
                        columnWidths: root.dbColumnWidths
                        columnKeys: ["name", "tdb", "partno", "imei", "barcode", "fact", "zibrano", "diff", "comment"]
                        visibleModelIndices: dbTable.visibleModelIndices
                        tableType: "db"
                        onHeaderRightClicked: function (col, x, y) {
                            _openColumnPopup("db", x, y)
                        }
                        onDiffHeaderClicked: function (x, y) {
                            _openDiffFilter("db", x, y)
                        }
                        onColumnWidthsEdited: function (widths) {
                            root.dbColumnWidths = widths
                            root._saveTableLayout()
                        }
                    }
                }

                DataTable {
                    id: dbTable
                    anchors.top: dbColumnHeaderFlick.bottom
                    anchors.topMargin: 8
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    showColumnHeader: false
                    tableModel: dbModel
                    tableType: "db"
                    columnKeys: ["name", "tdb", "partno", "imei", "barcode", "fact", "zibrano", "diff", "comment"]
                    columnWidths: root.dbColumnWidths
                    hiddenColumns: root.hiddenDbCols
                    selectedRows: root.dbSelection
                    onColumnWidthsEdited: function (widths) {
                        root.dbColumnWidths = widths
                        root._saveTableLayout()
                    }
                    onCellClicked: function (row, col, text) {
                        _handleCellClick("db", row, col, text)
                    }
                    onCellDoubleClicked: function (row, col, text, cx, cy, cw, ch) {
                        _handleCellEdit("db", row, col, text, cx, cy, cw, ch)
                    }
                    onRowRightClicked: function (row, mx, my) {
                        _handleRightClick("db", row, mx, my)
                    }
                    onDiffHeaderClicked: function (mx, my) {
                        _openDiffFilter("db", mx, my)
                    }
                    onHeaderRightClicked: function (col, mx, my) {
                        _openColumnPopup("db", mx, my)
                    }
                }
                    }
            }

            }

        }
    }

    LoaderOverlay { id: loaderOverlay }
    ToastManager { id: toastManager }
    ContextMenu {
        id: contextMenu
        parent: root.contentItem
    }

    MouseArea {
        id: editorDismissLayer
        parent: root.contentItem
        anchors.fill: parent
        z: Theme.zPopup
        visible: cellEditor.active
        enabled: cellEditor.active
        hoverEnabled: false
        onClicked: cellEditor.finishFromOutsideClick()
    }

    ColumnPopup {
        id: columnPopup
    }

    DiffFilterPopup {
        id: diffFilterPopup
    }

    CellTooltip { id: cellTooltip }

    CellEditor {
        id: cellEditor
        parent: root.contentItem
        onEditConfirmed: function(row, col, value) { _commitEdit(row, col, value) }
    }

    DialogBuild {
        id: dialogBuild
        onBuildRequested: function(obsh, imei, sverka) {
            saveFileDialog.nameFilters = ["Text files (*.txt)"]
            saveFileDialog.currentAction = "buildFile"
            saveFileDialog.buildPaths = { obsh: obsh, imei: imei, sverka: sverka }
            saveFileDialog.open()
        }
        onPickFileRequested: function(field) {
            openFileDialog.nameFilters = ["Excel files (*.xls *.xlsx)", "All files (*)"]
            openFileDialog.fileMode = FileDialog.OpenFile
            openFileDialog.currentAction = "buildPick_" + field
            openFileDialog.open()
        }
    }

    DialogInvoice {
        id: dialogInvoice
        onPasteRequested: function(barcodes, quantities) {
            var bcLines = barcodes.split(/\r?\n/)
            var qLines = quantities.split(/\r?\n/)
            var rows = []
            var n = Math.max(bcLines.length, qLines.length)
            for (var i = 0; i < n; i++) {
                var ident = (bcLines[i] || "").trim()
                if (!ident) continue
                var qStr = (qLines[i] || "").trim()
                var q = qStr ? Math.max(1, Math.floor(parseFloat(qStr.replace(",", ".")) || 1)) : 1
                rows.push({ ident: ident, qty: q })
            }
            if (rows.length > 0) {
                loaderOverlay.active = true
                loaderOverlay.message = "Застосування списку..."
                invoiceCtrl.applyPastedBarcodes(rows)
            }
        }
        onFileImportRequested: function(path) {
            if (path) {
                loaderOverlay.active = true
                loaderOverlay.message = "Обробка накладної..."
                invoiceCtrl.importFromFile(path)
            }
        }
        onPickFileRequested: {
            openFileDialog.nameFilters = ["Excel files (*.xls *.xlsx)", "All files (*)"]
            openFileDialog.fileMode = FileDialog.OpenFile
            openFileDialog.currentAction = "invoicePick"
            openFileDialog.open()
        }
    }

    DialogSettings {
        id: dialogSettings
    }

    ClearConfirmPopup {
        id: clearConfirmDialog
        onConfirmed: {
            loaderOverlay.active = true
            loaderOverlay.message = "Очищення..."
            dbCtrl.clearAll()
        }
    }

    FileDialog {
        id: openFileDialog
        property string currentAction: ""
        fileMode: FileDialog.OpenFile
        onAccepted: {
            var path = root._fileUrlToPath(selectedFile)
            if (currentAction === "loadDatabase") {
                loaderOverlay.active = true
                loaderOverlay.message = "Завантаження бази..."
                dbCtrl.loadDatabase(path)
            } else if (currentAction === "invoicePick") {
                dialogInvoice.setFilePath(path)
            } else if (currentAction.startsWith("buildPick_")) {
                var field = currentAction.replace("buildPick_", "")
                if (field === "obsh") dialogBuild.pathObsh = path
                else if (field === "imei") dialogBuild.pathImei = path
                else if (field === "sverka") dialogBuild.pathSverka = path
            }
        }
    }

    FileDialog {
        id: saveFileDialog
        property string currentAction: ""
        property var buildPaths: ({})
        fileMode: FileDialog.SaveFile
        onAccepted: {
            var path = root._fileUrlToPath(selectedFile)
            if (currentAction === "exportExcel") {
                loaderOverlay.active = true
                loaderOverlay.message = "Генерація Excel..."
                exportCtrl.exportExcel(path)
            } else if (currentAction === "buildFile") {
                loaderOverlay.active = true
                loaderOverlay.message = "Збирання файлу..."
                dbCtrl.buildFile(buildPaths.obsh || "", buildPaths.imei || "", buildPaths.sverka || "", path)
            }
        }
    }

    Shortcut { sequence: "Ctrl+Z"; onActivated: scanCtrl.undoLast() }
    Shortcut {
        sequence: "Delete"
        onActivated: {
            var sel = _currentSelection()
            var indices = Object.keys(sel).filter(function(k) { return sel[k] }).map(Number)
            if (indices.length === 0) return
            if (activeTab === "scan") {
                scanCtrl.deleteRows(indices)
                root.scanSelection = {}
            } else if (activeTab === "db") {
                dbCtrl.deleteRows(indices)
                root.dbSelection = {}
            }
        }
    }

    Connections {
        target: scanCtrl
        function onScanCompleted(status, message) {
            loaderOverlay.active = false
            if (status === "error") toastManager.show(message, true)
            else header.focusScan()
        }
    }

    Connections {
        target: dbCtrl
        function onOperationCompleted(ok, msg) {
            loaderOverlay.active = false
            toastManager.show(msg, !ok)
            if (ok) {
                activeTab = "scan"
                header.focusScan()
            }
        }
    }

    Connections {
        target: invoiceCtrl
        function onImportCompleted(ok, msg) {
            loaderOverlay.active = false
            toastManager.show(msg, !ok)
            if (ok) activeTab = "scan"
        }
    }

    Connections {
        target: exportCtrl
        function onExportCompleted(ok, msg) {
            loaderOverlay.active = false
            toastManager.show(ok ? "Експортовано: " + msg : msg, !ok)
        }
    }

    Connections {
        target: searchCtrl
        function onSearchMatchesFound(matches) {
            root._applySearchMatches(matches)
        }
        function onNoResults() {
            root._setSearchNoMatches()
        }
    }

    Connections {
        target: serverHost
        function onModelsRefreshed() {
            var q = String(root._lastSearchQuery).trim()
            if (q.length)
                root._runTableSearchFromField(q)
        }
    }

    Connections {
        target: contextMenu
        function onDeleteSelected() {
            var sel = _currentSelection()
            var indices = Object.keys(sel).filter(function(k) { return sel[k] }).map(Number)
            if (indices.length === 0) return
            if (activeTab === "scan") {
                scanCtrl.deleteRows(indices)
                root.scanSelection = {}
            } else if (activeTab === "db") {
                dbCtrl.deleteRows(indices)
                root.dbSelection = {}
            }
        }
        function onTableSearchFocusRequested() {
            header.focusTableSearch()
        }
    }

    Connections {
        target: columnPopup
        function onColumnVisibilityChanged(colIndex, isVisible) {
            var type = root._popupTableType
            var commentIdx = type === "scan" ? 10 : 8
            if (colIndex === commentIdx)
                return
            var arr
            if (type === "scan") arr = root.hiddenScanCols.slice()
            else arr = root.hiddenDbCols.slice()

            var pos = arr.indexOf(colIndex)
            if (isVisible && pos >= 0)
                arr.splice(pos, 1)
            else if (!isVisible && pos < 0)
                arr.push(colIndex)

            if (type === "scan") root.hiddenScanCols = arr
            else root.hiddenDbCols = arr
            root._saveTableLayout()
        }
    }

    Connections {
        target: diffFilterPopup
        function onFilterApplied(selectedKeys) {
            var type = root._popupTableType
            if (type === "scan") scanModel.applyDiffFilter(selectedKeys)
            else if (type === "db") dbModel.applyDiffFilter(selectedKeys)
        }
    }

    function _currentSelection() {
        if (activeTab === "scan") return scanSelection
        return dbSelection
    }

    function _selectRow(type, row) {
        var sel = {}
        sel[row] = true
        if (type === "scan")
            root.scanSelection = sel
        else
            root.dbSelection = sel
    }

    function _handleCellClick(type, row, col, text) {
        _selectRow(type, row)
        var t = text !== undefined && text !== null ? String(text) : ""
        root._pendingCellCopyText = t
        cellCopyDelayTimer.restart()
    }

    function _handleRightClick(type, row, mx, my) {
        cellCopyDelayTimer.stop()
        _selectRow(type, row)
        var local = root.contentItem.mapFromGlobal(mx, my)
        contextMenu.show(local.x, local.y)
    }

    function _clampPopup(popup, localX, localY) {
        var maxX = root.width - popup.width - 8
        var maxY = root.height - popup.height - 8
        popup.x = Math.max(8, Math.min(localX, maxX))
        popup.y = Math.max(8, Math.min(localY, maxY))
    }

    function _openDiffFilter(type, mx, my) {
        contextMenu.hide()
        columnPopup.close()
        diffFilterPopup.close()
        root._popupTableType = type

        var model = type === "scan" ? scanModel : dbModel
        diffFilterPopup.diffValues = model.getUniqueDiffValues()
        var local = root.contentItem.mapFromGlobal(mx, my)
        _clampPopup(diffFilterPopup, local.x, local.y)
        diffFilterPopup.open()
    }

    function _openColumnPopup(type, mx, my) {
        contextMenu.hide()
        columnPopup.close()
        diffFilterPopup.close()
        root._popupTableType = type

        var tbl = _activeTable()
        var names = []
        var hidden = type === "scan" ? hiddenScanCols
                                     : hiddenDbCols
        var modelIdxs = []
        if (tbl && tbl.tableModel) {
            var commentCol = tbl.columnKeys ? tbl.columnKeys.indexOf("comment") : -1
            for (var i = 0; i < tbl.tableModel.columnCount(); i++) {
                if (i === commentCol)
                    continue
                names.push(tbl.tableModel.headerData(i, Qt.Horizontal))
                modelIdxs.push(i)
            }
        }
        columnPopup.columnNames = names
        columnPopup.columnModelIndices = modelIdxs
        columnPopup.hiddenColumns = hidden
        var local = root.contentItem.mapFromGlobal(mx, my)
        _clampPopup(columnPopup, local.x, local.y)
        columnPopup.open()
    }

    function _handleCellEdit(type, row, col, text, cx, cy, cw, ch) {
        cellCopyDelayTimer.stop()
        contextMenu.hide()
        var keys = type === "db"
            ? ["name","tdb","partno","imei","barcode","fact","zibrano","diff","comment"]
            : ["time","name","tdb","partno","imei","barcode","fact","qty","zibrano","diff","comment"]
        var field = keys[col]
        if (field === "zibrano" || field === "diff")
            return
        var local = root.contentItem.mapFromGlobal(cx, cy)
        cellEditor.open(row, col, text, local.x, local.y, cw, ch)
        cellEditor._editType = type
    }

    function _commitEdit(row, col, value) {
        var type = cellEditor._editType || activeTab
        if (type === "db") {
            var dbRow = dbModel.get_row_data(row)
            var dbField = ["name","tdb","partno","imei","barcode","fact","zibrano","diff","comment"][col]
            if (dbField === "zibrano" || dbField === "diff") return
            if (dbRow && dbField) dbCtrl.updateDbCell(parseInt(dbRow.id), dbField, value)
        } else if (type === "scan") {
            var scanRow = scanModel.get_row_data(row)
            var scanField = ["time","name","tdb","partno","imei","barcode","fact","qty","zibrano","diff","comment"][col]
            if (scanField === "zibrano" || scanField === "diff") return
            if (scanRow && scanField) {
                var iid = scanRow.item_id !== undefined && scanRow.item_id !== "" ? scanRow.item_id : scanRow.id
                scanCtrl.updateScanCell(parseInt(scanRow.scan_id), parseInt(iid), scanField, value)
            }
        }
    }

    function _activeTable() {
        if (activeTab === "scan") return scanTable
        return dbTable
    }

    function _defaultScanColumnWidths() {
        return [100, 720, 100, 130, 120, 160, 80, 100, 90, 100, 160]
    }

    function _defaultDbColumnWidths() {
        return [950, 100, 130, 120, 160, 80, 90, 100, 160]
    }

    function _parseColumnWidthArray(stored, expectedLen, defFn) {
        if (!stored || String(stored).length === 0)
            return defFn()
        try {
            var a = JSON.parse(String(stored))
            if (!a || a.length !== expectedLen)
                return defFn()
            var out = []
            for (var i = 0; i < expectedLen; i++) {
                var w = Math.round(Number(a[i]))
                if (isNaN(w) || w < 24 || w > 8000)
                    return defFn()
                out.push(w)
            }
            return out
        } catch (e) {
            return defFn()
        }
    }

    function _parseHiddenColArray(stored) {
        if (!stored || String(stored).length === 0)
            return []
        try {
            var a = JSON.parse(String(stored))
            if (!a || !a.length)
                return []
            var out = []
            for (var i = 0; i < a.length; i++) {
                var c = Math.round(Number(a[i]))
                if (!isNaN(c))
                    out.push(c)
            }
            return out
        } catch (e) {
            return []
        }
    }

    function _loadTableLayout() {
        scanColumnWidths = _parseColumnWidthArray(settingsCtrl.load("table/scanColumnWidths", ""), 11, _defaultScanColumnWidths)
        dbColumnWidths = _parseColumnWidthArray(settingsCtrl.load("table/dbColumnWidths", ""), 9, _defaultDbColumnWidths)
        hiddenScanCols = _parseHiddenColArray(settingsCtrl.load("table/hiddenScanCols", "")).filter(function (c) {
            return c !== 10
        })
        hiddenDbCols = _parseHiddenColArray(settingsCtrl.load("table/hiddenDbCols", "")).filter(function (c) {
            return c !== 8
        })
    }

    function _saveTableLayout() {
        settingsCtrl.save("table/scanColumnWidths", JSON.stringify(scanColumnWidths))
        settingsCtrl.save("table/dbColumnWidths", JSON.stringify(dbColumnWidths))
        settingsCtrl.save("table/hiddenScanCols", JSON.stringify(hiddenScanCols.filter(function (c) {
            return c !== 10
        })))
        settingsCtrl.save("table/hiddenDbCols", JSON.stringify(hiddenDbCols.filter(function (c) {
            return c !== 8
        })))
    }

    Component.onCompleted: {
        root._syncModeFromController()
        Theme.applyFromSettings()
        _loadTableLayout()
        header.focusScan()
    }
}
