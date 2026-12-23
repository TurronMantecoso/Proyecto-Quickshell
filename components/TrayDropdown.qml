pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets

// Indicador discreto de la bandeja del sistema con desplegable bajo demanda.
// Se abre con hover (retardo) o clic; los menús de cada icono usan TrayMenu.
Item {
    id: raiz

    // Estado del overlay exclusivo "tray" controlado por shell.qml
    property bool overlayAbierto: false
    property bool otroOverlayAbierto: false

    // Fijado = abierto con clic (o IPC); no se cierra al salir el puntero.
    property bool fijado: false

    // Índice de la celda cuyo menú contextual está abierto (-1 = ninguno)
    property int indiceMenuAbierto: -1

    readonly property var elementos: SystemTray.items.values
    readonly property bool hayElementos: elementos.length > 0
    readonly property bool menuAbierto: indiceMenuAbierto >= 0

    signal solicitudAbrir()
    signal solicitudCerrar()

    visible: hayElementos

    implicitWidth: Ui.s(20) + Ui.s(4) * 2
    implicitHeight: Ui.s(20) + Ui.s(4) * 2
    width: implicitWidth
    height: implicitHeight

    // Fondo de botón, con el mismo lenguaje visual que StatusIcon
    Rectangle {
        anchors.fill: parent
        radius: Ui.s(2)

        color: raiz.overlayAbierto || indicadorPointer.containsMouse
            ? Theme.colHover
            : "transparent"

        border.width: Math.max(1, Ui.s(1))
        border.color: raiz.overlayAbierto
            ? Theme.colAccent
            : (indicadorPointer.containsMouse ? Theme.colAccent : "transparent")

        Behavior on color {
            ColorAnimation { duration: 120 }
        }

        Behavior on border.color {
            ColorAnimation { duration: 120 }
        }
    }

    // Rejilla 3x3 de puntos: indicador minimalista de bandeja
    Canvas {
        id: iconoIndicador

        anchors.centerIn: parent
        width: Ui.s(16)
        height: Ui.s(16)

        property color colorTrazo: raiz.overlayAbierto
                || indicadorPointer.containsMouse
            ? Theme.colText
            : Theme.colAccent

        onColorTrazoChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.fillStyle = colorTrazo

            var paso = width / 4
            var lado = Math.max(2, width * 0.16)
            for (var f = 0; f < 3; ++f) {
                for (var c = 0; c < 3; ++c) {
                    var cx = paso * (c + 1)
                    var cy = paso * (f + 1)
                    ctx.fillRect(cx - lado / 2, cy - lado / 2, lado, lado)
                }
            }
        }
    }

    function programarCierre() {
        if (fijado || menuAbierto)
            return
        if (indicadorPointer.containsMouse || punteroEnPanel)
            return
        cerrarTimer.restart()
    }

    property bool punteroEnPanel: false

    function actualizarGrabFocus() {
        var debe = raiz.fijado && raiz.overlayAbierto && popup.visible
        if (popup.grabFocus !== debe)
            popup.grabFocus = debe
    }

    function actualizarPopup() {
        var debe = raiz.overlayAbierto && raiz.hayElementos
        if (debe) {
            // Primero se muestra el popup y después se toma el foco: tomar
            // grabFocus antes de estar visible hace que se cierre solo.
            if (!popup.visible)
                popup.visible = true
            actualizarGrabFocus()
        } else {
            if (popup.grabFocus)
                popup.grabFocus = false
            if (popup.visible)
                popup.visible = false
        }
    }

    onFijadoChanged: actualizarGrabFocus()

    onOverlayAbiertoChanged: {
        if (overlayAbierto) {
            cerrarTimer.stop()
            abrirHoverTimer.stop()
            // Apertura externa (IPC): queda fijado para admitir clic fuera/Escape.
            if (!indicadorPointer.containsMouse)
                fijado = true
        } else {
            fijado = false
            indiceMenuAbierto = -1
            punteroEnPanel = false
            abrirHoverTimer.stop()
            cerrarTimer.stop()
        }
        actualizarPopup()
    }

    onHayElementosChanged: {
        if (!hayElementos) {
            fijado = false
            indiceMenuAbierto = -1
            if (overlayAbierto)
                solicitudCerrar()
        }
        actualizarPopup()
    }

    onMenuAbiertoChanged: {
        if (menuAbierto)
            cerrarTimer.stop()
        else if (overlayAbierto)
            programarCierre()
    }

    Component.onCompleted: actualizarPopup()

    MouseArea {
        id: indicadorPointer

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onClicked: {
            if (!raiz.overlayAbierto) {
                raiz.fijado = true
                raiz.solicitudAbrir()
            } else if (!raiz.fijado) {
                // Un primer clic sobre el hover lo fija; otro clic lo cierra.
                raiz.fijado = true
            } else {
                raiz.solicitudCerrar()
            }
        }

        onEntered: {
            cerrarTimer.stop()
            if (!raiz.overlayAbierto && !raiz.otroOverlayAbierto)
                abrirHoverTimer.restart()
        }

        onExited: {
            abrirHoverTimer.stop()
            raiz.programarCierre()
        }
    }

    Timer {
        id: abrirHoverTimer

        interval: 200
        repeat: false

        onTriggered: {
            if (indicadorPointer.containsMouse
                    && !raiz.overlayAbierto
                    && !raiz.otroOverlayAbierto) {
                raiz.fijado = false
                raiz.solicitudAbrir()
            }
        }
    }

    Timer {
        id: cerrarTimer

        interval: 220
        repeat: false

        onTriggered: {
            if (!raiz.fijado
                    && !raiz.menuAbierto
                    && !indicadorPointer.containsMouse
                    && !raiz.punteroEnPanel) {
                raiz.solicitudCerrar()
            }
        }
    }

    PopupWindow {
        id: popup

        visible: false
        color: "transparent"
        grabFocus: false

        implicitWidth: panel.implicitWidth
        implicitHeight: panel.implicitHeight

        anchor.item: raiz
        anchor.edges: Edges.Bottom | Edges.Right
        anchor.gravity: Edges.Bottom | Edges.Left
        anchor.margins.top: Ui.s(4)

        onVisibleChanged: {
            if (!visible) {
                raiz.punteroEnPanel = false
                if (raiz.overlayAbierto)
                    raiz.solicitudCerrar()
            }
        }

        Item {
            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: raiz.solicitudCerrar()

            Rectangle {
                id: panel

                anchors.fill: parent

                readonly property int celda: Ui.s(34)
                readonly property int separacion: Ui.s(6)
                readonly property int margen: Ui.s(7)
                readonly property int maxColumnas: 6
                readonly property int columnas: Math.min(
                    Math.max(raiz.elementos.length, 1),
                    maxColumnas
                )
                readonly property int filas: Math.ceil(
                    raiz.elementos.length / columnas
                )

                implicitWidth: margen * 2
                    + columnas * celda
                    + (columnas - 1) * separacion
                implicitHeight: margen * 2
                    + filas * celda
                    + (filas - 1) * separacion

                color: Theme.colBackground
                radius: Ui.s(2)
                border.width: Math.max(1, Ui.s(1))
                border.color: Theme.colLine

                HoverHandler {
                    id: panelHover

                    onHoveredChanged: {
                        raiz.punteroEnPanel = hovered
                        if (hovered)
                            cerrarTimer.stop()
                        else
                            raiz.programarCierre()
                    }
                }

                Grid {
                    anchors.centerIn: parent
                    columns: panel.columnas
                    rowSpacing: panel.separacion
                    columnSpacing: panel.separacion

                    Repeater {
                        model: raiz.elementos

                        delegate: Rectangle {
                            id: celdaBandeja

                            required property var modelData
                            required property int index

                            readonly property string titulo: modelData.tooltipTitle
                                || modelData.title
                                || modelData.id
                                || "APLICACIÓN"

                            width: panel.celda
                            height: panel.celda

                            color: pointerBandeja.containsMouse
                                || menuBandeja.abierto
                                ? Theme.colHover
                                : Theme.colPanel
                            radius: Ui.s(2)
                            border.width: Math.max(1, Ui.s(1))
                            border.color: pointerBandeja.containsMouse
                                || menuBandeja.abierto
                                ? Theme.colAccent
                                : Theme.colSoftLine

                            Behavior on color {
                                ColorAnimation { duration: 110 }
                            }
                            Behavior on border.color {
                                ColorAnimation { duration: 110 }
                            }

                            IconImage {
                                id: iconoBandeja

                                anchors.centerIn: parent
                                implicitSize: Ui.s(20)
                                width: Ui.s(20)
                                height: Ui.s(20)
                                source: celdaBandeja.modelData.icon
                            }

                            TrayMenu {
                                id: menuBandeja

                                activo: raiz.overlayAbierto
                                menuHandle: celdaBandeja.modelData.menu
                                ancla: iconoBandeja

                                onAbiertoChanged: {
                                    if (abierto) {
                                        raiz.indiceMenuAbierto = celdaBandeja.index
                                    } else if (raiz.indiceMenuAbierto
                                            === celdaBandeja.index) {
                                        raiz.indiceMenuAbierto = -1
                                    }
                                }
                            }

                            Component.onDestruction: {
                                if (raiz.indiceMenuAbierto === celdaBandeja.index)
                                    raiz.indiceMenuAbierto = -1
                            }

                            MouseArea {
                                id: pointerBandeja

                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton
                                    | Qt.RightButton
                                    | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor

                                onClicked: function(event) {
                                    var elemento = celdaBandeja.modelData
                                    if (!elemento)
                                        return

                                    if (event.button === Qt.LeftButton) {
                                        if (elemento.onlyMenu && elemento.hasMenu) {
                                            menuBandeja.open()
                                        } else {
                                            elemento.activate()
                                        }
                                    } else if (event.button === Qt.RightButton) {
                                        if (elemento.hasMenu)
                                            menuBandeja.open()
                                    } else if (event.button === Qt.MiddleButton) {
                                        elemento.secondaryActivate()
                                    }
                                }

                                onWheel: function(wheel) {
                                    var elemento = celdaBandeja.modelData
                                    if (elemento) {
                                        elemento.scroll(
                                            wheel.angleDelta.y,
                                            wheel.angleDelta.x > wheel.angleDelta.y
                                        )
                                    }
                                }
                            }

                            // Tooltip del elemento
                            PopupWindow {
                                id: tooltipBandeja

                                visible: false
                                color: "transparent"

                                anchor.item: celdaBandeja
                                anchor.edges: Edges.Bottom
                                anchor.gravity: Edges.Bottom
                                anchor.margins.top: Ui.s(4)

                                implicitWidth: tipBandeja.implicitWidth
                                implicitHeight: tipBandeja.implicitHeight

                                Rectangle {
                                    id: tipBandeja

                                    anchors.fill: parent
                                    implicitWidth: Math.max(
                                        Ui.s(90),
                                        tipColumna.implicitWidth + Ui.s(16)
                                    )
                                    implicitHeight: tipColumna.implicitHeight + Ui.s(10)

                                    color: Theme.colBackground
                                    border.width: Math.max(1, Ui.s(1))
                                    border.color: Theme.colLine
                                    radius: Ui.s(1)

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: Ui.s(2)
                                        color: Theme.colAccent
                                    }

                                    Column {
                                        id: tipColumna

                                        anchors.centerIn: parent
                                        anchors.horizontalCenterOffset: Ui.s(1)
                                        spacing: Ui.s(2)

                                        Text {
                                            text: celdaBandeja.titulo
                                            color: Theme.colText
                                            font.family: Ui.fuente
                                            font.pixelSize: Ui.s(9)
                                            font.letterSpacing: Ui.f(0.4)
                                        }

                                        Text {
                                            visible: text.length > 0
                                            text: celdaBandeja.modelData.tooltipDescription
                                                || celdaBandeja.modelData.title
                                                || ""
                                            color: Theme.colMuted
                                            font.family: Ui.fuente
                                            font.pixelSize: Ui.s(8)
                                            font.letterSpacing: Ui.f(0.3)
                                        }
                                    }
                                }
                            }

                            Timer {
                                id: mostrarTipBandeja

                                interval: 300
                                repeat: false

                                onTriggered: {
                                    if (pointerBandeja.containsMouse
                                            && !menuBandeja.visible)
                                        tooltipBandeja.visible = true
                                }
                            }

                            Connections {
                                target: pointerBandeja

                                function onEntered() {
                                    mostrarTipBandeja.restart()
                                }

                                function onExited() {
                                    mostrarTipBandeja.stop()
                                    tooltipBandeja.visible = false
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
