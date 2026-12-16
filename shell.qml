
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland

import "./components"
import "./modules"

PanelWindow {
    // Posición de la barra
    anchors {
        top: true
        left: true
        right: true
    }

    // Apariencia de la ventana
    implicitHeight: 36
    color: "#171717"


    // Indicadores y reloj
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12

        FocusedWindow {}

        // Indicadores a la derecha
        Item {
            Layout.fillWidth: true
        }

        RowLayout {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: 10

            StatusIcon { icono: "cpu.svg" }
            Battery{}
            NetworkStatus{}
            Audio{
                id: audio
            }

            Clock {
                color: "#C8B99F"
                font.pixelSize: 14
            }
        }
    }

    // Workspaces centrados en la pantalla
    Row {
        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: Hyprland.workspaces

            delegate: Workspace {
                numero: modelData.id
                activo: modelData.focused

                alHacerClick: function() {
                    modelData.activate()
                }
            }
        }
    }

    VolumeOSD{
        volumen: audio.volumen
        silenciado: audio.silenciado
        fuenteAudio: audio
    }
}
