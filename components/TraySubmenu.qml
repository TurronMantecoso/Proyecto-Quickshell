pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// Submenú emergente anclado a la derecha de una fila del menú.
PopupWindow {
    id: raiz

    property var menuHandle: null
    property Item ancla: null
    property bool abierto: false

    signal cerrarMenu()

    visible: abierto && menuHandle !== null && ancla !== null

    color: "transparent"
    grabFocus: false

    implicitWidth: panel.implicitWidth
    implicitHeight: panel.implicitHeight

    anchor.item: ancla
    anchor.edges: Edges.Right
    anchor.gravity: Edges.Right

    TrayMenuPanel {
        id: panel

        anchors.fill: parent
        menuHandle: raiz.menuHandle
        menuActivo: raiz.visible
        onCerrarMenu: raiz.cerrarMenu()
    }
}
