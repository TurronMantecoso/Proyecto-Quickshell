import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// Muestra brevemente el estado de Bloq Mayús / Bloq Num tras un cambio.
// Fuente: LEDs de bloqueo del kernel (/sys/class/leds/*::capslock y
// *::numlock). Hyprland no emite un evento IPC fiable para estos bloqueos,
// así que se vigila el estado con un bucle ligero (sin invocar hyprctl).
PanelWindow {
    id: osd

    property bool capsActivo: false
    property bool numActivo: false
    property bool inicializado: false
    property bool osdActivo: false

    property string etiqueta: ""
    property bool encendido: false

    aboveWindows: true
    exclusionMode: ExclusionMode.Ignore
    visible: false

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: Ui.s(106)

    margins {
        top: Ui.s(46)
    }

    color: "transparent"

    function procesarLectura(linea) {
        var partes = String(linea || "").trim().split(/\s+/)
        if (partes.length < 2)
            return

        var caps = Number(partes[0]) === 1
        var num = Number(partes[1]) === 1

        if (!inicializado) {
            inicializado = true
            capsActivo = caps
            numActivo = num
            return
        }

        var cambioCaps = caps !== capsActivo
        var cambioNum = num !== numActivo
        capsActivo = caps
        numActivo = num

        if (!cambioCaps && !cambioNum)
            return

        if (cambioCaps && cambioNum) {
            etiqueta = "BLOQ MAYÚS " + (caps ? "ON" : "OFF")
                + " · BLOQ NUM " + (num ? "ON" : "OFF")
            encendido = caps || num
        } else if (cambioCaps) {
            etiqueta = "BLOQ MAYÚS"
            encendido = caps
        } else {
            etiqueta = "BLOQ NUM"
            encendido = num
        }

        mostrar()
    }

    function mostrar() {
        osd.visible = true
        osd.osdActivo = true
        ocultarOSD.restart()
        ocultarVentana.stop()
    }

    Rectangle {
        id: osdRectangle

        width: Ui.s(280)
        height: Ui.s(54)
        anchors.horizontalCenter: parent.horizontalCenter

        opacity: osd.osdActivo ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }

        color: Theme.colBarButton
        radius: Ui.s(12)

        border {
            width: Math.max(1, Ui.s(1))
            color: Theme.colLine
        }

        Row {
            anchors.fill: parent
            anchors.leftMargin: Ui.s(16)
            anchors.rightMargin: Ui.s(16)
            spacing: Ui.s(12)

            // Indicador de estado del bloqueo
            Rectangle {
                width: Ui.s(20)
                height: Ui.s(30)
                anchors.verticalCenter: parent.verticalCenter
                radius: Ui.s(2)
                color: "transparent"
                border.width: Math.max(1, Ui.s(1))
                border.color: osd.encendido ? Theme.colAccent : Theme.colLine

                readonly property real relleno: osd.encendido
                    ? Math.max(2, Ui.s(8))
                    : Math.max(2, Ui.s(4))

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.relleno
                    height: parent.relleno
                    radius: Math.ceil(width / 2)
                    color: osd.encendido ? Theme.colAccent : Theme.colDim

                    Behavior on width {
                        NumberAnimation {
                            duration: 150
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on height {
                        NumberAnimation {
                            duration: 150
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            Rectangle {
                width: Math.max(1, Ui.s(1))
                height: Ui.s(24)

                anchors.verticalCenter: parent.verticalCenter

                color: Theme.colLine
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Ui.s(160)
                text: osd.etiqueta
                elide: Text.ElideRight
                color: Theme.colText
                font.pixelSize: Ui.s(12)
                font.family: Ui.fuente
                font.letterSpacing: Ui.f(0.4)
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: osd.encendido ? "ON" : "OFF"
                color: osd.encendido ? Theme.colAccent : Theme.colMuted
                font.pixelSize: Ui.s(12)
                font.family: Ui.fuente
            }
        }
    }

    // Vigila los LEDs de bloqueo del kernel; solo emite cuando cambia el estado.
    Process {
        id: lectorBloqueos

        command: [
            "sh", "-c",
            "prev=''; " +
            "while true; do " +
            "caps=0; num=0; " +
            "for f in /sys/class/leds/*::capslock/brightness; do " +
            "[ -r \"$f\" ] || continue; " +
            "v=''; IFS= read -r v < \"$f\" || true; " +
            "[ \"$v\" = \"1\" ] && caps=1; " +
            "done; " +
            "for f in /sys/class/leds/*::numlock/brightness; do " +
            "[ -r \"$f\" ] || continue; " +
            "v=''; IFS= read -r v < \"$f\" || true; " +
            "[ \"$v\" = \"1\" ] && num=1; " +
            "done; " +
            "cur=\"$caps $num\"; " +
            "if [ \"$cur\" != \"$prev\" ]; then echo \"$cur\"; prev=\"$cur\"; fi; " +
            "sleep 0.3; " +
            "done"
        ]

        running: true

        stdout: SplitParser {
            onRead: function(line) {
                osd.procesarLectura(line)
            }
        }
    }

    Timer {
        id: ocultarOSD

        interval: 1300
        repeat: false

        onTriggered: {
            osd.osdActivo = false
            ocultarVentana.restart()
        }
    }

    Timer {
        id: ocultarVentana

        interval: 250
        repeat: false

        onTriggered: {
            osd.visible = false
        }
    }
}
