
import QtQuick
import Quickshell
import Quickshell.Hyprland

Row {
    id: focusedWindow

    spacing: 10

    property var ventana: Hyprland.activeToplevel
    property string clase: ventana?.wayland?.appId ?? ""

    property var aplicacion:
        DesktopEntries.byId(clase + ".desktop")
        ?? DesktopEntries.heuristicLookup(clase)

    Image {
        width: 24
        height: 24

        anchors.verticalCenter: parent.verticalCenter

        visible: !!focusedWindow.aplicacion?.icon

        source: visible
            ? Quickshell.iconPath(focusedWindow.aplicacion.icon)
            : ""

        fillMode: Image.PreserveAspectFit
    }

    Column {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3

        Text {
            width: 260

            text: focusedWindow.ventana?.title ?? "Sin ventana"
            color: "#C8B99F"

            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        Text {
            text: focusedWindow.aplicacion?.name ?? "Aplicación desconocida"
            color: "#A49B8C"
            font.pixelSize: 11
        }
    }
}
