
import QtQuick

Rectangle {
    // Propiedades del workspace
    property int numero: 1
    property bool activo: false
    property var alHacerClick: function() {}

    // Dimensiones y forma
    width: activo ? 36 : 30
    height: 22
    y: (parent.height - height) / 2

    //radius: height / 2

    // Apariencia
    color: activo ? "#A58B65" : "#292929"

    // Número del workspace
    Text {
        anchors.centerIn: parent

        text: numero
        color: activo ? "#292929" : "#A49B8C"
    }

    // Interacción
    MouseArea {
        anchors.fill: parent

        onClicked: alHacerClick()
        cursorShape: Qt.PointingHandCursor
    }

    // Animaciones
    Behavior on width {
        NumberAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    Behavior on color {
        ColorAnimation {
            duration: 180
        }
    }
}
