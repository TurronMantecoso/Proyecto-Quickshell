import QtQuick

// Deslizador horizontal reutilizable (volumen, micrófono, brillo).
// Soporta arrastre, clic en la pista, rueda del ratón y botón de silencio.
Item {
    id: root

    property string etiqueta: ""
    property real valor: 0          // 0..1
    property bool silenciado: false
    property bool mostrarSilencio: false

    signal movido(real nuevoValor)
    signal silencioAlternado()

    readonly property real paso: 0.05

    implicitHeight: Ui.s(38)
    implicitWidth: Ui.s(180)

    function limitar(v) {
        return Math.max(0, Math.min(1, v))
    }

    function fijarDesdeX(x) {
        root.movido(root.limitar(x / pista.width))
    }

    Text {
        id: etiqueta

        anchors.left: parent.left
        anchors.top: parent.top
        anchors.leftMargin: Ui.s(6)
        text: root.etiqueta
        color: "#A49B8C"
        font.family: "monospace"
        font.pixelSize: Ui.s(9)
        font.letterSpacing: Ui.f(0.8)
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: Ui.s(6)
        anchors.top: parent.top
        spacing: Ui.s(8)

        // Botón de mute
        Rectangle {
            visible: root.mostrarSilencio
            width: textoMute.implicitWidth + Ui.s(10)
            height: Ui.s(16)
            radius: Ui.s(1)
            color: root.silenciado
                ? "#3A2B23"
                : (mutePointer.containsMouse ? "#2E2C28" : "transparent")
            border.width: Math.max(1, Ui.s(1))
            border.color: root.silenciado ? "#A65F42" : "#5A554D"

            Behavior on color {
                ColorAnimation { duration: 110 }
            }

            Text {
                id: textoMute

                anchors.centerIn: parent
                text: root.silenciado ? "SIL" : "SON"
                color: root.silenciado ? "#D19A7D" : "#A49B8C"
                font.family: "monospace"
                font.pixelSize: Ui.s(8)
                font.letterSpacing: Ui.f(0.6)
            }

            MouseArea {
                id: mutePointer

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.silencioAlternado()
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.silenciado && root.mostrarSilencio
                ? "MUTE"
                : Math.round(root.valor * 100) + "%"
            color: root.silenciado && root.mostrarSilencio ? "#A65F42" : "#C8B99F"
            font.family: "monospace"
            font.pixelSize: Ui.s(9)
            font.letterSpacing: Ui.f(0.6)
        }
    }

    // Pista
    Rectangle {
        id: pista

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Ui.s(4)
        anchors.leftMargin: Ui.s(6)
        anchors.rightMargin: Ui.s(6)

        height: Ui.s(10)
        color: "transparent"

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: Math.max(1, Ui.s(3))
            color: "#3A3833"
        }

        Rectangle {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: pista.width * root.limitar(root.valor)
            height: Math.max(1, Ui.s(3))
            color: root.silenciado && root.mostrarSilencio ? "#A65F42" : "#A58B65"

            Behavior on width {
                enabled: !arrastre.pressed
                NumberAnimation { duration: 90 }
            }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: Math.round((pista.width - width) * root.limitar(root.valor))
            width: Ui.s(5)
            height: Ui.s(14)
            radius: Ui.s(1)
            color: arrastre.pressed ? "#E0D3BB" : "#C8B99F"
            border.width: Math.max(1, Ui.s(1))
            border.color: "#1C1C1A"
        }

        MouseArea {
            id: arrastre

            anchors.fill: parent
            anchors.topMargin: -Ui.s(6)
            anchors.bottomMargin: -Ui.s(6)
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.PointingHandCursor

            onPressed: function(mouse) {
                root.fijarDesdeX(mouse.x)
            }

            onPositionChanged: function(mouse) {
                if (pressed)
                    root.fijarDesdeX(mouse.x)
            }

            onWheel: function(wheel) {
                if (wheel.angleDelta.y === 0)
                    return
                var delta = wheel.angleDelta.y > 0 ? root.paso : -root.paso
                root.movido(root.limitar(root.valor + delta))
            }
        }
    }
}
