import QtQuick

StatusIcon {
    id: cpu

    property var monitor: null

    readonly property real porcentaje: monitor ? monitor.porcentaje : 0
    readonly property int nucleos: monitor ? monitor.nucleos : 0

    icono: "cpu.svg"
    clickable: true

    tooltip: "CPU " + Math.round(porcentaje) + "%"
        + (nucleos > 0 ? " · " + nucleos + " NÚCLEOS" : "")
}
