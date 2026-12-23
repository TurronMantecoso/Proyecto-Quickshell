import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// Muestra un OSD cuando cambia el brillo de la retroiluminación.
// Lee directamente /sys/class/backlight para funcionar con cualquier método
// de cambio (binds de Hyprland, brightnessctl, logind, etc.).
PanelWindow {
    id: osd

    property real nivel: 0
    property bool disponible: false
    property bool inicializado: false
    property int ultimoPorcentaje: -1
    property bool osdActivo: false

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

        var actual = Number(partes[0])
        var maximo = Number(partes[1])
        if (!isFinite(actual) || !isFinite(maximo) || maximo <= 0)
            return

        var nuevoNivel = Math.max(0, Math.min(1, actual / maximo))
        var porcentaje = Math.round(nuevoNivel * 100)

        disponible = true
        nivel = nuevoNivel

        if (!inicializado) {
            inicializado = true
            ultimoPorcentaje = porcentaje
            return
        }

        if (porcentaje !== ultimoPorcentaje) {
            ultimoPorcentaje = porcentaje
            mostrar()
        }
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

            Image {
                width: Ui.s(20)
                height: Ui.s(20)

                anchors.verticalCenter: parent.verticalCenter

                source: Qt.resolvedUrl("../assets/icons/brightness.svg")
                fillMode: Image.PreserveAspectFit
            }

            Rectangle {
                width: Math.max(1, Ui.s(1))
                height: Ui.s(24)

                anchors.verticalCenter: parent.verticalCenter

                color: Theme.colLine
            }

            Rectangle {
                width: Ui.s(150)
                height: Math.max(1, Ui.s(5))

                anchors.verticalCenter: parent.verticalCenter

                radius: Ui.s(2)
                color: Theme.colLineStrong

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(osd.nivel, 1))
                    height: parent.height
                    radius: parent.radius

                    color: Theme.colText

                    Behavior on width {
                        NumberAnimation {
                            duration: 150
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter

                text: Math.round(osd.nivel * 100) + "%"
                color: Theme.colText
                font.pixelSize: Ui.s(13)
                font.family: Ui.fuente
            }
        }
    }

    // Vigila el brillo (/sys/class/backlight o estado de brightness-step en escritorio)
    Process {
        id: lectorBrillo

        command: [
            "sh", "-c",
            "state=\"${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/brightness\"; " +
            "while true; do " +
            "d=''; " +
            "for c in /sys/class/backlight/*; do " +
            "if [ -r \"$c/brightness\" ] && [ -r \"$c/max_brightness\" ]; then d=\"$c\"; break; fi; " +
            "done; " +
            "if [ -n \"$d\" ]; then " +
            "b=$(cat \"$d/brightness\" 2>/dev/null); " +
            "m=$(cat \"$d/max_brightness\" 2>/dev/null); " +
            "echo \"${b:-0} ${m:-0}\"; " +
            "elif [ -n \"${HYPRLAND_INSTANCE_SIGNATURE:-}\" ]; then " +
            "b=$(cat \"$state\" 2>/dev/null); " +
            "case \"$b\" in ''|*[!0-9]*) b=100 ;; esac; " +
            "echo \"$b 100\"; " +
            "fi; sleep 0.3; done"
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

        interval: 1500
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
