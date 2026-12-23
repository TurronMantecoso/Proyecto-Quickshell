import QtQuick
import Quickshell
import "../components"

PanelWindow {
    id: osd

    property real volumen: 0
    property bool silenciado: false
    property var fuenteAudio: null
    property bool audioInicializado: false
    property bool osdActivo: false

    onFuenteAudioChanged: {
        if (fuenteAudio?.salida?.ready) {
            audioInicializado = true
        }
    }

    Component.onCompleted: {
        //console.log("Salida lista:", fuenteAudio?.salida?.ready)
    }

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
                    width: osd.silenciado
                        ? 0
                        : parent.width * Math.max(0, Math.min(osd.volumen, 1))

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

                text: osd.silenciado
                    ? "MUTE"
                    : Math.round(osd.volumen * 100) + "%"

                color: Theme.colText
                font.pixelSize: Ui.s(13)
                font.family: Ui.fuente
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

    // Detectar inicialización del dispositivo
    Connections {
        target: osd.fuenteAudio?.salida

        function onReadyChanged() {
            osd.audioInicializado = osd.fuenteAudio.salida.ready
            console.log("OSD: dispositivo listo:", osd.audioInicializado)
        }
    }
    // Detectar cambios de volumen y silencio
    Connections {
        target: osd.fuenteAudio

        function onVolumenChanged() {
            console.log("OSD: volumen detectado")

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
