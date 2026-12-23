pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// Menú contextual estilizado para los iconos de la bandeja del sistema.
// Sustituye al QsMenuAnchor por defecto y ancla el popup al icono pulsado.
PopupWindow {
    id: raiz

    property var menuHandle: null
    property Item ancla: null
    property bool abierto: false
    property bool activo: true

    // La visibilidad se gestiona de forma imperativa para que el descarte
    // por clic fuera (grabFocus) no rompa el enlace de la propiedad.
    visible: false

    color: "transparent"
    grabFocus: true

    implicitWidth: panel.implicitWidth
    implicitHeight: panel.implicitHeight

    anchor.item: ancla
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: Ui.s(4)

    function actualizarVisible() {
        var debe = activo && abierto && menuHandle !== null && ancla !== null
        if (visible !== debe)
            visible = debe
    }

    function open() {
        if (!activo)
            return
        abierto = true
    }

    function close() {
        abierto = false
    }

    onVisibleChanged: {
        if (!visible && abierto)
            abierto = false
    }

    onAbiertoChanged: {
        actualizarVisible()
        if (abierto)
            panel.reiniciar()
    }

    onMenuHandleChanged: {
        if (menuHandle === null)
            abierto = false
        actualizarVisible()
    }

    onAnclaChanged: actualizarVisible()

    onActivoChanged: {
        if (!activo)
            abierto = false
        actualizarVisible()
    }

    Item {
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: raiz.abierto = false

        TrayMenuPanel {
            id: panel

            anchors.fill: parent
            menuHandle: raiz.menuHandle
            menuActivo: raiz.abierto && raiz.visible

            onCerrarMenu: raiz.abierto = false
        }
    }
}
