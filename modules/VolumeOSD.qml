import QtQuick
import Quickshell


PanelWindow {
    id: osd

    property real volumen: 0
    property bool silenciado: false
    property var fuenteAudio: null
    property bool audioInicializado: false
    property bool osdActivo: false

    aboveWindows: true
    exclusionMode: ExclusionMode.Ignore
    visible: false

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 106

    margins {
        top: 46
    }

    color: "transparent"

    Rectangle {
        id: osdRectangle

        width: 280
        height: 54
        anchors.horizontalCenter: parent.horizontalCenter

        opacity: osd.osdActivo ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }

        color: "#292929"
        radius: 12

        border {
            width: 1
            color: "#5A554D"
        }

        Row {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 12

            Image {
                width: 20
                height: 20

                anchors.verticalCenter: parent.verticalCenter

                source: Qt.resolvedUrl(
                    "../assets/icons/" + (
                        osd.silenciado
                            ? "volume-off.svg"
                            : osd.volumen <= 0.3
                                ? "volume.svg"
                                : osd.volumen <= 0.6
                                    ? "volume-1.svg"
                                    : "volume-2.svg"
                    )
                )

                fillMode: Image.PreserveAspectFit
            }

            Rectangle {
                width: 1
                height: 24

                anchors.verticalCenter: parent.verticalCenter

                color: "#5A554D"
            }

            Rectangle {
                width: 150
                height: 5

                anchors.verticalCenter: parent.verticalCenter

                radius: 2
                color: "#49443D"

                Rectangle {
                    width: osd.silenciado
                        ? 0
                        : parent.width * Math.max(0, Math.min(osd.volumen, 1))

                    height: parent.height
                    radius: parent.radius

                    color: "#C8B99F"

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

                text: osd.silenciado
                    ? "MUTE"
                    : Math.round(osd.volumen * 100) + "%"

                color: "#C8B99F"
                font.pixelSize: 13
                font.family: "monospace"
            }
        }
    }

    // Detectar inicialización del dispositivo
    Connections {
        target: osd.fuenteAudio?.salida

        function onReadyChanged() {
            if (osd.fuenteAudio.salida.ready) {
                osd.audioInicializado = true
            }
        }
    }

    // Detectar cambios de volumen y silencio
    Connections {
        target: osd.fuenteAudio

        function onVolumenChanged() {
            if (osd.audioInicializado) {
                osd.visible = true
                osd.osdActivo = true
                ocultarOSD.restart()
            }
        }

        function onSilenciadoChanged() {
            if (osd.audioInicializado) {
                osd.visible = true
                osd.osdActivo = true
                ocultarOSD.restart()
            }
        }
    }

    // Temporizador principal
    Timer {
        id: ocultarOSD

        interval: 1500
        repeat: false

        onTriggered: {
            osd.osdActivo = false
            ocultarVentana.start()
        }
    }

    // Ocultar la ventana después del fundido
    Timer {
        id: ocultarVentana

        interval: 250
        repeat: false

        onTriggered: {
            osd.visible = false
        }
    }
}
