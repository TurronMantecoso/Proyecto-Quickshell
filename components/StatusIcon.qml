
import QtQuick

Image {
    property string icono: ""

    source: Qt.resolvedUrl("../assets/icons/" + icono)

    sourceSize.width: 20
    sourceSize.height: 20

    width: 20
    height: 20

    fillMode: Image.PreserveAspectFit
}
