pragma Singleton
import QtQuick

// Paleta fija YoRHa del shell.
// Única fuente de verdad para los colores: no se genera dinámicamente ni
// depende del wallpaper. Los valores son los que ya usaba la interfaz.
QtObject {
    // --- Superficies ---
    readonly property color colBackground: "#1C1C1A"
    readonly property color colPanel: "#232321"
    readonly property color colPanelAlt: "#20201E"
    readonly property color colBar: "#171717"
    readonly property color colBarButton: "#292929"
    readonly property color colPanelHover: "#262522"
    readonly property color colActiveBg: "#332F2A"
    readonly property color colPowerHover: "#2E2420"

    // --- Líneas y separadores ---
    readonly property color colLine: "#5A554D"
    readonly property color colSoftLine: "#3A3833"
    readonly property color colLineStrong: "#49443D"

    // --- Texto ---
    readonly property color colText: "#C8B99F"
    readonly property color colMuted: "#A49B8C"
    readonly property color colDim: "#6E6A62"
    readonly property color colMutedDim: "#8F887B"
    readonly property color colBright: "#E0D3BB"

    // --- Acento y estados ---
    readonly property color colAccent: "#A58B65"
    readonly property color colWarning: "#A65F42"
    readonly property color colWarningSoft: "#3A2B23"
    readonly property color colWarningText: "#D19A7D"

    // --- Interacción ---
    readonly property color colHover: "#2E2C28"
    readonly property color colHoverSoft: "#2A2926"
    readonly property color colHoverDeep: "#332E27"

    // --- Alias semánticos usados por componentes existentes ---
    readonly property color colTrack: colSoftLine
    readonly property color colGuide: colHover

    // --- Velo de los overlays a pantalla completa ---
    readonly property color colScrim: "#990C0C0B"
}
