import QtQuick
import Quickshell.Services.Pipewire

// Estado de audio compartido entre todas las barras y el OSD.
Item {
    id: monitor

    property var salida: Pipewire.defaultAudioSink

    readonly property real volumen: salida?.ready ? salida.audio.volume : 0
    readonly property bool silenciado: salida?.ready ? salida.audio.muted : false

    PwObjectTracker {
        objects: [monitor.salida]
    }
}
