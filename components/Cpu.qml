import QtQuick
import Quickshell.Io

StatusIcon {
    id: cpu

    property real porcentaje: 0
    property real totalAnterior: -1
    property real idleAnterior: 0
    property int nucleos: 0

    icono: "cpu.svg"
    clickable: true

    tooltip: "CPU " + Math.round(porcentaje) + "%"
        + (nucleos > 0 ? " · " + nucleos + " NÚCLEOS" : "")

    function actualizar(texto) {
        if (!texto)
            return

        var lineas = texto.split("\n")
        if (lineas.length === 0)
            return

        var partes = lineas[0].trim().split(/\s+/)
        if (partes.length < 8 || partes[0] !== "cpu")
            return

        var valores = []
        for (var i = 1; i <= 8; i++)
            valores.push(Number(partes[i]) || 0)

        var idle = valores[3] + valores[4]
        var total = 0
        for (var j = 0; j < valores.length; j++)
            total += valores[j]

        if (totalAnterior >= 0 && total > totalAnterior) {
            var deltaTotal = total - totalAnterior
            var deltaIdle = idle - idleAnterior
            porcentaje = Math.max(
                0,
                Math.min(100, (1 - deltaIdle / deltaTotal) * 100)
            )
        }

        totalAnterior = total
        idleAnterior = idle

        var conteo = 0
        for (var k = 1; k < lineas.length; k++) {
            if (/^cpu\d+/.test(lineas[k]))
                conteo++
        }
        nucleos = conteo
    }

    Timer {
        interval: 1500
        running: true
        repeat: true
        triggeredOnStart: true

        onTriggered: cpuStat.running = true
    }

    Process {
        id: cpuStat

        command: ["cat", "/proc/stat"]

        stdout: StdioCollector {
            id: collector

            onStreamFinished: cpu.actualizar(collector.text)
        }
    }
}
