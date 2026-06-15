import QtQuick
import Qt5Compat.GraphicalEffects
import ".."

DropShadow {
    /// Залишено для читабельності викликів; усі tier дають один профіль (як хедер).
    property string tier: "button"

    transparentBorder: true
    cached: true
    spread: Theme.elevShadowSpread
    horizontalOffset: Theme.elevShadowOffsetX(tier)
    verticalOffset: Theme.elevShadowOffsetY(tier)
    radius: Theme.elevShadowBlur(tier)
    samples: Theme.elevShadowSamples
    color: Qt.rgba(
        Theme.elevShadowColor.r,
        Theme.elevShadowColor.g,
        Theme.elevShadowColor.b,
        Math.min(1.0, Theme.elevShadowColor.a * Theme.neonGlowIntensity)
    )
}
