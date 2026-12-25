import QtQuick
import Quickshell.Services.Pipewire

// Estado de audio compartido entre todas las barras, el panel y el OSD.
// Es el único PwObjectTracker del shell: evita que varios trackers
// bindeen/unbineen los mismos proxies PipeWire (fuente del crash en
// pw_proxy_destroy de Quickshell 0.3.2).
Item {
    id: monitor

    property var salida: Pipewire.defaultAudioSink
    property var fuente: Pipewire.defaultAudioSource

    // Todos los sinks de salida (sin exigir `ready`, para que los trackers
    // puedan enlazar dispositivos nuevos).
    readonly property var salidas: {
        var valores = Pipewire.nodes ? Pipewire.nodes.values : []
        var lista = []
        for (var i = 0; i < valores.length; i++) {
            var n = valores[i]
            if (n && n.isSink && !n.isStream)
                lista.push(n)
        }
        return lista
    }

    readonly property real volumen: salida?.ready ? salida.audio.volume : 0
    readonly property bool silenciado: salida?.ready ? salida.audio.muted : false

    // Lista única (sin duplicados) de objetos a mantener enlazados.
    readonly property var objetosPipewire: {
        var lista = []
        function agregar(o) {
            if (o && lista.indexOf(o) === -1)
                lista.push(o)
        }
        agregar(monitor.salida)
        agregar(monitor.fuente)
        for (var i = 0; i < monitor.salidas.length; i++)
            agregar(monitor.salidas[i])
        return lista
    }

    PwObjectTracker {
        objects: monitor.objetosPipewire
    }
}
