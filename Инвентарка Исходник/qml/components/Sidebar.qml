import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import ".."
import "../atoms"

Item {
    id: root

    width: 340
    anchors.top: parent.top
    anchors.bottom: parent.bottom

    property bool isOpen: false
    /// 0 — меню дій, 1 — локальний сервер (LAN)
    property int sidebarTab: 0
    readonly property int _bodyWidth: root.width - 64
    /// При завершенні додатка контекстний serverHost може стати null раніше за QML — коротке замикання.
    readonly property bool _serverHostOk: serverHost != null

    signal loadDatabaseClicked()
    signal buildFileClicked()
    signal invoiceClicked()
    signal exportExcelClicked()
    signal clearClicked()
    signal settingsClicked()
    signal closeRequested()
    signal listenUrlCopied()
    signal lanPasswordSaved()

    x: isOpen ? 0 : -width
    z: Theme.zSidebar

    Behavior on x {
        NumberAnimation {
            duration: 300
            easing.type: Easing.OutExpo
        }
    }

    FontLoader {
        id: axiMarkFont
        source: Qt.resolvedUrl("../fonts/Axi.ttf")
    }

    Item {
        id: panel
        anchors.fill: parent
        clip: true

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusMd
            color: Theme.chromeSidebarFill
            border.width: 1
            border.color: Theme.chromeSidebarBorder
        }

        Rectangle {
            z: 10
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            width: 1
            color: Theme.chromeSidebarDivider
        }
    }

    /// Декоративна «A» (Style 6 Gold) + «created by» зліва, дрібніше (~1/12 від базового px; десктоп −25% від 250)
    Item {
        id: sidebarMarkBg
        z: 0
        anchors.fill: parent
        clip: true

        RowLayout {
            id: sidebarBottomRow
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 32
            spacing: 10
            /// База 250 px; на десктопі застосунку зменшено на 25% (×0.75)
            readonly property int axiMarkPx: Math.round(250 * 0.75)

            Text {
                id: axiByline
                text: "created by"
                font.pixelSize: Math.max(10, Math.round(sidebarBottomRow.axiMarkPx / 12))
                font.italic: true
                font.weight: Font.Medium
                font.family: "Segoe Script"
                color: Theme.textMuted
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: 6
            }

            Item {
                id: axiMarkGroup
                Layout.alignment: Qt.AlignBottom
                width: axiMarkFace.implicitWidth
                height: axiMarkFace.implicitHeight + 8

                property int pressOffset: 0
                Behavior on pressOffset {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.InOutQuad
                    }
                }
                transform: Translate {
                    y: axiMarkGroup.pressOffset
                }

                Text {
                    id: axiMarkFace
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    text: "A"
                    font.family: axiMarkFont.status === FontLoader.Ready && axiMarkFont.name.length > 0
                        ? axiMarkFont.name
                        : Theme.fontUI
                    font.pixelSize: sidebarBottomRow.axiMarkPx
                    font.weight: Font.Normal
                    color: "#ffd700"
                    horizontalAlignment: Text.AlignHCenter
                    z: 8
                    layer.enabled: true
                    layer.smooth: true
                    layer.effect: DropShadow {
                        transparentBorder: true
                        cached: true
                        horizontalOffset: 0
                        verticalOffset: 18
                        radius: 30
                        samples: 28
                        spread: 0.06
                        color: "#e6000000"
                    }
                }

                Repeater {
                    model: 7
                    Text {
                        required property int index
                        text: "A"
                        font.family: axiMarkFace.font.family
                        font.pixelSize: axiMarkFace.font.pixelSize
                        font.weight: axiMarkFace.font.weight
                        color: ["#c5a000", "#b08d00", "#9b7b00", "#866800", "#715500", "#5c4500", "#473500"][index]
                        anchors.horizontalCenter: axiMarkFace.horizontalCenter
                        anchors.top: axiMarkFace.top
                        anchors.topMargin: index + 1
                        horizontalAlignment: Text.AlignHCenter
                        z: -7 + index
                    }
                }

                MouseArea {
                    z: 100
                    anchors.fill: parent
                    hoverEnabled: false
                    onPressed: axiMarkGroup.pressOffset = 4
                    onReleased: axiMarkGroup.pressOffset = 0
                    onCanceled: axiMarkGroup.pressOffset = 0
                }
            }
        }
    }

    ColumnLayout {
        z: 1
        anchors.fill: parent
        anchors.margins: 32
        spacing: 12

        Item {
            id: titleHeaderWrap
            Layout.fillWidth: true
            /// Column не вміє від’ємний spacing — піднімаємо другий ряд вгору (перекриття), щоб міжряддя було менше за 0 px.
            readonly property int lineOverlap: 12
            readonly property int chromePad: 12
            implicitHeight: titleBlock.implicitHeight + 2 * chromePad
            Layout.preferredHeight: implicitHeight

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusMd
                z: 0
                layer.enabled: true
                layer.effect: ThemeElevatedShadow {
                    tier: "button"
                }
                color: Theme.chromeHeaderFill
                border.width: 1
                border.color: Theme.chromeHeaderBorder
            }

            Item {
                id: titleBlock
                z: 1
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: titleHeaderWrap.chromePad
                implicitHeight: titleTopRow.implicitHeight + invLine.height - titleHeaderWrap.lineOverlap

                RowLayout {
                    id: titleTopRow
                    width: parent.width
                    spacing: 12

                    Item {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: 36
                        Layout.minimumHeight: 36
                        clip: true

                        Text {
                            id: titleMeasureKv
                            visible: false
                            text: "KvShop"
                            font.family: Theme.fontUI
                            font.pixelSize: 22
                            font.weight: Font.Bold
                        }

                        LongShadowText {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(72, titleMeasureKv.implicitWidth + 18)
                            height: 34
                            text: "KvShop"
                            hovered: false
                            shadowLight: "#cef5df"
                            shadowDark: Qt.darker("#cef5df", 2.55)
                            frontColor: Theme.primaryButton
                            frontColorHover: Theme.primaryButton
                            fontPixelSize: 22
                            fontWeight: Font.Bold
                            steps: 4
                            horizontalAlignment: Text.AlignLeft
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    ClayButton {
                        text: "✕"
                        implicitWidth: 32
                        implicitHeight: 32
                        leftPadding: 0
                        rightPadding: 0
                        onClicked: root.closeRequested()
                    }
                }

                Item {
                    id: invLine
                    width: parent.width
                    height: 34
                    anchors.top: titleTopRow.bottom
                    anchors.topMargin: -titleHeaderWrap.lineOverlap
                    clip: true
                    z: 1

                    LongShadowText {
                        anchors.fill: parent
                        text: "Inventory"
                        hovered: false
                        shadowLight: "#e8e4fa"
                        shadowDark: Qt.darker("#e8e4fa", 2.85)
                        frontColor: Theme.textMain
                        frontColorHover: Theme.textMain
                        fontPixelSize: 20
                        fontWeight: Font.DemiBold
                        steps: 4
                        horizontalAlignment: Text.AlignLeft
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ClayButton {
                text: "Меню"
                Layout.fillWidth: true
                primary: root.sidebarTab === 0
                onClicked: root.sidebarTab = 0
            }
            ClayButton {
                text: "Сервер"
                Layout.fillWidth: true
                primary: root.sidebarTab === 1
                onClicked: root.sidebarTab = 1
            }
        }

        StackLayout {
            id: stackPages
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: root.sidebarTab

            ScrollView {
                clip: true
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                Column {
                    width: root._bodyWidth
                    spacing: 16

                    ClayButton {
                        text: "Завантажити базу"
                        iconText: "📥"
                        hero: true
                        width: parent.width
                        onClicked: root.loadDatabaseClicked()
                    }

                    ClayButton {
                        text: "Зібрати файл"
                        iconText: "⚙️"
                        hero: true
                        width: parent.width
                        onClicked: root.buildFileClicked()
                    }

                    ClayButton {
                        text: "📄 Накладна"
                        width: parent.width
                        onClicked: root.invoiceClicked()
                    }

                    ClayButton {
                        text: "📤 Експорт таблиць (Excel)"
                        width: parent.width
                        onClicked: root.exportExcelClicked()
                    }

                    ClayButton {
                        text: "🗑 Очистити"
                        danger: true
                        width: parent.width
                        onClicked: root.clearClicked()
                    }

                    ClayButton {
                        text: "⚙ Налаштування теми"
                        width: parent.width
                        onClicked: root.settingsClicked()
                    }
                }
            }

            ScrollView {
                clip: true
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                Column {
                    width: root._bodyWidth
                    spacing: 10

                    Control {
                        id: srvCtl
                        width: parent.width
                        hoverEnabled: true
                        padding: 0
                        topPadding: 0
                        bottomPadding: 0
                        leftPadding: 0
                        rightPadding: 0
                        ToolTip.visible: hovered
                        ToolTip.delay: 400
                        ToolTip.timeout: 10000
                        ToolTip.text: qsTr("Якщо сервер уже запущено — після зміни пароля зупиніть і знову «Запустити сервер», щоб веб підхопив новий секрет.")
                        contentItem: ClayButton {
                            width: srvCtl.availableWidth
                            text: (_serverHostOk && serverHost.serverRunning) ? "Зупинити сервер" : "Запустити сервер"
                            primary: _serverHostOk && serverHost.serverRunning
                            onClicked: {
                                if (!_serverHostOk)
                                    return
                                if (serverHost.serverRunning)
                                    serverHost.stopServer()
                                else
                                    serverHost.startServer()
                            }
                        }
                    }

                    PopupBackedText {
                        width: parent.width
                        wrapToParent: true
                        text: qsTr("Порт сервера в мережі завжди 8787 (TCP). Додайте дозвіл у брандмауері Windows для цього порту або для KvShop_Inventory.exe.")
                        color: Theme.textMuted
                        font.pixelSize: Theme.fontPx(-1)
                    }

                    Column {
                        width: parent.width
                        spacing: 8

                        Control {
                            id: pwdFieldCtl
                            width: parent.width
                            hoverEnabled: true
                            padding: 0
                            topPadding: 0
                            bottomPadding: 0
                            leftPadding: 0
                            rightPadding: 0
                            ToolTip.visible: hovered
                            ToolTip.delay: 400
                            ToolTip.timeout: 10000
                            ToolTip.text: qsTr("Пароль для веб-клієнта в LAN (той самий секрет, що й «Bearer» у браузері). Після зміни збережіть і перезапустіть сервер.")
                            contentItem: ClayInput {
                                id: lanPasswordField
                                width: pwdFieldCtl.availableWidth
                                echoMode: TextInput.Password
                                monospace: true
                                placeholderText: "Пароль доступу"
                            }
                        }

                        ClayButton {
                            text: "Зберегти пароль"
                            width: parent.width
                            onClicked: {
                                if (!_serverHostOk) {
                                    return
                                }
                                serverHost.saveLanPassword(lanPasswordField.text)
                                root.lanPasswordSaved()
                            }
                        }
                    }

                    ClayButton {
                        text: "Скопіювати адресу"
                        width: parent.width
                        onClicked: {
                            if (_serverHostOk) {
                                serverHost.copyListenUrlToClipboard()
                                root.listenUrlCopied()
                            }
                        }
                    }

                    Connections {
                        target: stackPages
                        function onCurrentIndexChanged() {
                            if (stackPages.currentIndex === 1 && _serverHostOk) {
                                lanPasswordField.text = serverHost.apiToken
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: qrServerImage.height + 16
                        color: Theme.surfaceInput
                        radius: Theme.radiusSm
                        border.width: 1
                        border.color: Theme.borderSubtle
                        Image {
                            id: qrServerImage
                            anchors.centerIn: parent
                            width: 168
                            height: 168
                            fillMode: Image.PreserveAspectFit
                            source: _serverHostOk ? serverHost.listenUrlQrDataUrl : ""
                            asynchronous: false
                            cache: true
                        }
                    }
                }
            }
        }
    }
}
