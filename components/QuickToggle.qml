import QtQuick

// Fila con interruptor estilo YoRHa para el panel de ajustes rápidos.
Item {
    id: root

    property string etiqueta: ""
    property string detalle: ""
    property bool activo: false

    signal alternado(bool nuevoEstado)

    implicitHeight: Ui.s(30)
    implicitWidth: Ui.s(180)

    Rectangle {
        anchors.fill: parent
        radius: Ui.s(1)
        color: pointer.containsMouse ? "#262522" : "transparent"

        Behavior on color {
            ColorAnimation { duration: 110 }
        }
    }

    Column {
        anchors.left: parent.left
        anchors.right: interruptor.left
        anchors.leftMargin: Ui.s(6)
        anchors.rightMargin: Ui.s(10)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Ui.s(1)

        Text {
            width: parent.width
            text: root.etiqueta
            color: root.activo ? "#C8B99F" : "#A49B8C"
            elide: Text.ElideRight
            font.family: "monospace"
            font.pixelSize: Ui.s(10)
            font.letterSpacing: Ui.f(0.7)
        }

        Text {
            visible: root.detalle.length > 0
            width: parent.width
            text: root.detalle
            color: "#6E6A62"
            elide: Text.ElideRight
            font.family: "monospace"
            font.pixelSize: Ui.s(8)
            font.letterSpacing: Ui.f(0.5)
        }
    }

    // Interruptor
    Rectangle {
        id: interruptor

        anchors.right: parent.right
        anchors.rightMargin: Ui.s(6)
        anchors.verticalCenter: parent.verticalCenter

        width: Ui.s(34)
        height: Ui.s(16)
        radius: Ui.s(2)

        color: root.activo ? "#A58B65" : "#2A2926"
        border.width: Math.max(1, Ui.s(1))
        border.color: root.activo ? "#C8B99F" : "#5A554D"

        Behavior on color {
            ColorAnimation { duration: 130 }
        }
        Behavior on border.color {
            ColorAnimation { duration: 130 }
        }

        Rectangle {
            id: perilla

            width: Ui.s(12)
            height: Ui.s(12)
            anchors.verticalCenter: parent.verticalCenter
            x: root.activo ? parent.width - width - Ui.s(2) : Ui.s(2)
            radius: Ui.s(1)

            color: root.activo ? "#1C1C1A" : "#8F887B"

            Behavior on x {
                NumberAnimation {
                    duration: 130
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on color {
                ColorAnimation { duration: 130 }
            }
        }
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.alternado(!root.activo)
    }
}
