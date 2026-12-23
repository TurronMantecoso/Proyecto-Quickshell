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
        color: pointer.containsMouse ? Theme.colPanelHover : "transparent"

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
            color: root.activo ? Theme.colText : Theme.colMuted
            elide: Text.ElideRight
            font.family: Ui.fuente
            font.pixelSize: Ui.s(10)
            font.letterSpacing: Ui.f(0.7)
        }

        Text {
            visible: root.detalle.length > 0
            width: parent.width
            text: root.detalle
            color: Theme.colDim
            elide: Text.ElideRight
            font.family: Ui.fuente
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

        color: root.activo ? Theme.colAccent : Theme.colHoverSoft
        border.width: Math.max(1, Ui.s(1))
        border.color: root.activo ? Theme.colText : Theme.colLine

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

            color: root.activo ? Theme.colBackground : Theme.colMutedDim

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
