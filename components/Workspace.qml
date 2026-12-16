import QtQuick

Rectangle {
    // Propiedades del workspace
    property int numero: 1
    property bool activo: false
    property var alHacerClick: function() {}

    // Dimensiones y forma
    width: activo ? Ui.s(36) : Ui.s(30)
    height: Ui.s(22)
    y: (parent.height - height) / 2

    //radius: height / 2

    // Apariencia
    color: activo ? "#A58B65" : "#292929"

    // Número del workspace
    Text {
        anchors.centerIn: parent

        text: numero
        color: activo ? "#292929" : "#A49B8C"
        font.pixelSize: Ui.s(Qt.application.font.pixelSize > 0 ? Qt.application.font.pixelSize : 12)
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
