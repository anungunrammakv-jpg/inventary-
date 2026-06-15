pragma Singleton
import QtQuick

QtObject {
    /// Зелений акцент — м’якший, не різкий
    property color accentColor: "#2a8558"

    /// Тінь об’єму — за замовчуванням як у CSS box-shadow: 5px 5px 5px black (колір у налаштуваннях теми)
    property color elevShadowColor: Qt.rgba(0, 0, 0, 0.5)

    property int baseFontSize: 13
    property string bgImagePath: ""
    property real bgImageOverlayOpacity: 0.55
    /// Множник сили тіні під елементами (`ThemeElevatedShadow`); не впливає на рамки чи заливки hover.
    property real neonGlowIntensity: 1.0

    /// Повтори назви режиму у фоні хедера (псевдовипадкові позиції, рівний текст)
    property int modeWatermarkCount: 6
    property int modeWatermarkSeed: 42

    readonly property color accentNeon: accentColor

    readonly property string bgImageUrlString: {
        if (!bgImagePath || String(bgImagePath).length === 0)
            return ""
        var p = String(bgImagePath).trim().replace(/\\/g, "/")
        if (p.indexOf("file:") === 0)
            return p
        return "file:///" + p
    }

    /// Фон вікна — світліший, м’який холодний сірий
    readonly property color bgFloor: "#aeb6c2"
    readonly property color scrimLight: Qt.rgba(0, 0, 0, 0.22)
    readonly property color scrimHeavy: Qt.rgba(0, 0, 0, 0.34)

    /// Попапи, контекст-меню — теплий папір, м’які межі
    readonly property color chromePanelFill: "#f5f3ee"
    readonly property color chromePanelBorder: "#a39e98"
    readonly property color divider: "#b8bec8"
    readonly property color chromePanelShadow: Qt.rgba(elevShadowColor.r, elevShadowColor.g, elevShadowColor.b, 0.10)

    /// Верхня панель — світліший хром
    readonly property color chromeHeaderFill: "#e6ebf2"
    readonly property color chromeHeaderBorder: "#8e98a8"
    readonly property color chromeHeaderBottomStripe: "#3aa06a"

    /// Сайдбар — м’який зелено-сірий
    readonly property color chromeSidebarFill: "#e0ede4"
    readonly property color chromeSidebarBorder: "#6a9a80"
    readonly property color chromeSidebarDivider: "#b5d4c4"

    readonly property color textBright: "#0c0d0f"
    readonly property color textMain: "#2a2c33"
    readonly property color textMuted: "#5c626c"
    readonly property color textOnAccent: "#ffffff"

    readonly property color surfaceTableCanvas: "#d8e8df"
    readonly property color surfaceCard: "#f5f3ee"
    readonly property color surfaceHover: "#eaf2ec"
    readonly property color surfaceGlass: "#f5f3ee"
    readonly property color surfaceHeaderShell: "#e6ebf2"
    readonly property color surfaceControl: "#f0ede6"
    readonly property color surfaceInput: "#faf9f5"
    readonly property color surfaceStat: "#dde4ee"
    readonly property color surfaceThChip: "#c8d9ce"
    readonly property color surfaceTableBody: "#d2e2d8"

    readonly property color tablePanelBorder: "#5a6f64"
    readonly property color tableGridLine: "#9ab5a4"
    /// Ледь помітні вертикалі між колонками (сірі, не зелені як grid-line у комірках за замовч.)
    readonly property color tableColumnDivider: Qt.rgba(0.52, 0.55, 0.58, 0.38)
    readonly property color tableHeaderBg: "#9bbbad"
    readonly property color tableRowA: "#d2e6da"
    readonly property color tableRowB: "#e2efe6"
    readonly property color tableRowHover: "#c0dcc8"
    readonly property color tableRowSelected: "#a8d4b8"
    readonly property color tableRowHighlight: "#b8e2c8"

    /// Горизонтальний відступ «полотна» рядка (rowBg) — той самий у рядку заголовків колонок, щоб вертикалі збігались
    readonly property int tableRowSideMargin: 10

    readonly property color surfaceTableHeader: tableHeaderBg

    readonly property color buttonFace: "#f0ece5"
    readonly property color buttonFaceHover: "#e5e1d9"
    readonly property color buttonBorder: "#aab8ae"
    readonly property color buttonBorderHover: "#729e86"
    readonly property color primaryButton: "#1f7a4c"
    readonly property color primaryButtonHover: "#2a9160"

    /// Стримані семантичні кольори
    readonly property color okColor: "#1a6d40"
    readonly property color warnColor: "#a84820"
    readonly property color errColor: "#a83232"

    readonly property color borderSubtle: "#d0cbc2"
    readonly property color glassRimLight: "#e4dfd6"
    readonly property color glassRimDark: "#9c9790"
    readonly property color glassGlossTop: "#ffffff"
    readonly property color glassShadeBottom: "transparent"
    readonly property color glassDropShadow: Qt.rgba(elevShadowColor.r, elevShadowColor.g, elevShadowColor.b, 0.20)

    /// Параметри тіні: зсув як 5px/5px, компактніше розмиття (як box-shadow у прикладі)
    readonly property real elevShadowSpread: 0.12
    readonly property int elevShadowSamples: 80
    readonly property real elevButtonOffsetX: 5
    readonly property real elevButtonOffsetY: 5
    readonly property int elevButtonBlur: 12
    readonly property real elevInputOffsetX: elevButtonOffsetX
    readonly property real elevInputOffsetY: elevButtonOffsetY
    readonly property int elevInputBlur: elevButtonBlur
    readonly property real elevPopupOffsetX: elevButtonOffsetX
    readonly property real elevPopupOffsetY: elevButtonOffsetY
    readonly property int elevPopupBlur: elevButtonBlur

    readonly property color chromeSolid: "#9ca3af"

    readonly property int popupBlurMax: 0

    readonly property color glassBlurTint: "#f5f3ee"
    readonly property color glassBlurTintVeil: "transparent"
    readonly property color popupBackdropTint: Qt.rgba(0, 0, 0, 0.2)

    readonly property color neonFillHover: Qt.rgba(accentNeon.r, accentNeon.g, accentNeon.b, 0.08)
    readonly property color neonFillActive: Qt.rgba(accentNeon.r, accentNeon.g, accentNeon.b, 0.14)
    readonly property color neonFillSelected: Qt.rgba(accentNeon.r, accentNeon.g, accentNeon.b, 0.12)
    readonly property color neonBorderHover: Qt.rgba(accentNeon.r, accentNeon.g, accentNeon.b, 0.35)
    readonly property color neonBorderMedium: accentColor
    readonly property color neonBorderSoft: "#c0bab2"
    readonly property color neonBorderStrong: accentColor
    readonly property color neonGlowInput: borderSubtle

    readonly property int radiusMd: 6
    readonly property int radiusSm: 4
    readonly property int rowHeight: 34

    function elevShadowBlur(tier) {
        return elevButtonBlur
    }

    function elevShadowOffsetY(tier) {
        return elevButtonOffsetY
    }

    function elevShadowOffsetX(tier) {
        return elevButtonOffsetX
    }

    readonly property string fontUI: "Inter"
    readonly property string fontMono: "JetBrains Mono"

    readonly property int zMain: 22
    readonly property int zTableHeader: 24
    readonly property int zHeader: 50
    readonly property int zOverlay: 90
    readonly property int zSidebar: 100
    readonly property int zTooltip: 1000
    readonly property int zPopup: 9999
    readonly property int zToast: 10000
    readonly property int zLoader: 99999

    function fontPx(delta) {
        var v = Math.round(baseFontSize + Number(delta))
        return v < 8 ? 8 : v
    }

    function applyFromSettings() {
        var ac = settingsCtrl.load("theme/accentColor", "")
        if (!ac || String(ac).length === 0)
            ac = settingsCtrl.load("theme/neonMaster", "")
        if (!ac || String(ac).length === 0)
            ac = settingsCtrl.load("theme/accentNeon", "")
        if (!ac || String(ac).length === 0)
            ac = "#2a8558"
        accentColor = ac

        baseFontSize = parseInt(String(settingsCtrl.load("theme/baseFontSize", "13")))
        bgImagePath = String(settingsCtrl.load("theme/bgImagePath", "") || "")
        bgImageOverlayOpacity = parseFloat(settingsCtrl.load("theme/bgImageOverlayOpacity", "0.55"))
        if (isNaN(baseFontSize)) baseFontSize = 13
        if (isNaN(bgImageOverlayOpacity)) bgImageOverlayOpacity = 0.55
        if (bgImageOverlayOpacity < 0) bgImageOverlayOpacity = 0
        if (bgImageOverlayOpacity > 0.92) bgImageOverlayOpacity = 0.92

        neonGlowIntensity = parseFloat(String(settingsCtrl.load("theme/neonGlowIntensity", "1")))
        if (isNaN(neonGlowIntensity)) neonGlowIntensity = 1.0
        if (neonGlowIntensity < 0.15) neonGlowIntensity = 0.15
        if (neonGlowIntensity > 2.5) neonGlowIntensity = 2.5

        var wmN = parseInt(String(settingsCtrl.load("header/modeWatermarkCount", "6")))
        if (isNaN(wmN)) wmN = 6
        modeWatermarkCount = Math.max(1, Math.min(24, wmN))
        var wmS = parseInt(String(settingsCtrl.load("header/modeWatermarkSeed", "42")))
        if (isNaN(wmS)) wmS = 42
        modeWatermarkSeed = wmS & 0x7fffffff

        var sh = settingsCtrl.load("theme/shadowColor", "")
        if (sh && String(sh).length > 0)
            elevShadowColor = String(sh)
        else
            elevShadowColor = Qt.rgba(0, 0, 0, 0.5)
    }

    function saveToSettings() {
        settingsCtrl.save("theme/accentColor", String(accentColor))
        settingsCtrl.save("theme/baseFontSize", String(baseFontSize))
        settingsCtrl.save("theme/bgImagePath", String(bgImagePath))
        settingsCtrl.save("theme/bgImageOverlayOpacity", String(bgImageOverlayOpacity))
        settingsCtrl.save("theme/shadowColor", String(elevShadowColor))
        settingsCtrl.save("theme/neonGlowIntensity", String(neonGlowIntensity))
        settingsCtrl.save("header/modeWatermarkCount", String(modeWatermarkCount))
        settingsCtrl.save("header/modeWatermarkSeed", String(modeWatermarkSeed))
    }

    function resetDefaults() {
        accentColor = "#2a8558"
        elevShadowColor = Qt.rgba(0, 0, 0, 0.5)
        baseFontSize = 13
        bgImagePath = ""
        bgImageOverlayOpacity = 0.55
        neonGlowIntensity = 1.0
        modeWatermarkCount = 6
        modeWatermarkSeed = 42
        saveToSettings()
    }
}
