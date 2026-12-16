import QtQuick
import Quickshell
import Quickshell.Hyprland

Row {
    id: focusedWindow

    spacing: Ui.s(10)

    property var ventana: Hyprland.activeToplevel
    property string clase: ventana?.wayland?.appId ?? ""

    property var aplicacion:
        DesktopEntries.byId(clase + ".desktop")
        ?? DesktopEntries.heuristicLookup(clase)

    Image {
        width: Ui.s(24)
        height: Ui.s(24)

        anchors.verticalCenter: parent.verticalCenter

        visible: !!focusedWindow.aplicacion?.icon

        source: visible
            ? Quickshell.iconPath(focusedWindow.aplicacion.icon)
            : ""

        fillMode: Image.PreserveAspectFit
    }

    Column {
        anchors.verticalCenter: parent.verticalCenter
        spacing: Ui.s(3)

        Text {
            width: Ui.s(260)

            text: focusedWindow.ventana?.title ?? "Sin ventana"
            color: "#C8B99F"
            font.pixelSize: Ui.s(Qt.application.font.pixelSize > 0 ? Qt.application.font.pixelSize : 12)

            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        Text {
            text: focusedWindow.aplicacion?.name ?? "Aplicación desconocida"
            color: "#A49B8C"
            font.pixelSize: Ui.s(11)
        }
    }
}
