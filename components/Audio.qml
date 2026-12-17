import QtQuick
import Quickshell.Services.Pipewire

StatusIcon {
    id: audio

    onVolumenChanged: {
        //console.log("Audio: volumen cambiado", volumen)
    }

    // Dispositivo de salida predeterminado
    property var salida: Pipewire.defaultAudioSink

    // Estado del audio
    property real volumen: salida?.ready ? salida.audio.volume : 0
    property bool silenciado: salida?.ready ? salida.audio.muted : false

    icono: silenciado
        ? "volume-off.svg"
        : volumen <= 0.3 ? "volume.svg"
        : volumen <= 0.6 ? "volume-1.svg"
        : "volume-2.svg"

    tooltip: silenciado
        ? "VOLUMEN · SILENCIADO"
        : "VOLUMEN " + Math.round(volumen * 100) + "%"

    // Seguimiento del dispositivo
    PwObjectTracker {
        objects: [audio.salida]
    }
}
