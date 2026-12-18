import QtQuick

Rectangle {
    id: workspace

    // Propiedades del workspace
    property int numero: 1
    property bool activo: false
    property var alHacerClick: function() {}

    // Dimensiones y forma (el activo es ligeramente más grueso)
    width: activo ? Ui.s(36) : Ui.s(30)
    height: activo ? Ui.s(26) : Ui.s(22)
    y: (parent.height - height) / 2
    radius: Ui.s(2)

    // Apariencia
    color: activo
        ? "#A58B65"
        : pointer.containsMouse
            ? "#332F2A"
            : "#292929"

    border.width: !activo && pointer.containsMouse ? Math.max(1, Ui.s(1)) : 0
    border.color: "#5A554D"

    transformOrigin: Item.Center
    scale: pointer.pressed ? 0.94 : 1.0

    // Número del workspace
    Text {
        anchors.centerIn: parent

        text: workspace.numero
        color: workspace.activo
            ? "#292929"
            : pointer.containsMouse
                ? "#C8B99F"
                : "#A49B8C"

        font.family: Ui.fuente
        font.pixelSize: Ui.s(Qt.application.font.pixelSize > 0 ? Qt.application.font.pixelSize : 12)

        Behavior on color {
            ColorAnimation { duration: 160 }
        }
    }

    // Interacción
    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onClicked: workspace.alHacerClick()
    }

    // Animaciones
    Behavior on width {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    Behavior on height {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    Behavior on color {
        ColorAnimation { duration: 180 }
    }

    Behavior on scale {
        NumberAnimation {
            duration: 90
            easing.type: Easing.OutCubic
        }
    }
}
