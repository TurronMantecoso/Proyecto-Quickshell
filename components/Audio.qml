import QtQuick

StatusIcon {
    id: audio

    property var monitor: null

    readonly property real volumen: monitor ? monitor.volumen : 0
    readonly property bool silenciado: monitor ? monitor.silenciado : false

    icono: silenciado
        ? "volume-off.svg"
        : volumen <= 0.3 ? "volume.svg"
        : volumen <= 0.6 ? "volume-1.svg"
        : "volume-2.svg"

    tooltip: silenciado
        ? "VOLUMEN · SILENCIADO"
        : "VOLUMEN " + Math.round(volumen * 100) + "%"
}
