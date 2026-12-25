pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"

// Menú de energía estilo YoRHa.
// Se abre desde el botón de encendido en el extremo izquierdo de la barra.
PanelWindow {
    id: menu

    property bool open: false
    property bool cerrando: false

    property int seleccion: -1
    property string confirmarId: ""

    readonly property var opciones: [
        {
            id: "lock",
            codigo: "01",
            etiqueta: "BLOQUEAR",
            descripcion: "BLOQUEAR SESIÓN",
            peligro: false,
            confirmar: false,
            comando: [Quickshell.shellPath("scripts/lock-session")]
        },
        {
            id: "suspend",
            codigo: "02",
            etiqueta: "SUSPENDER",
            descripcion: "SUSPENDER EQUIPO",
            peligro: false,
            confirmar: false,
            comando: ["systemctl", "suspend"]
        },
        {
            id: "logout",
            codigo: "03",
            etiqueta: "CERRAR SESIÓN",
            descripcion: "SALIR DE HYPRLAND",
            peligro: false,
            confirmar: true,
            comando: ["hyprctl", "dispatch", "exit"]
        },
        {
            id: "reboot",
            codigo: "04",
            etiqueta: "REINICIAR",
            descripcion: "REINICIAR EQUIPO",
            peligro: true,
            confirmar: true,
            comando: ["systemctl", "reboot"]
        },
        {
            id: "shutdown",
            codigo: "05",
            etiqueta: "APAGAR",
            descripcion: "APAGAR EQUIPO",
            peligro: true,
            confirmar: true,
            comando: ["systemctl", "poweroff"]
        }
    ]

    signal closeRequested()

    // Paleta YoRHa
    readonly property color colBackground: Theme.colBackground
    readonly property color colPanel: Theme.colPanel
    readonly property color colLine: Theme.colLine
    readonly property color colSoftLine: Theme.colSoftLine
    readonly property color colText: Theme.colText
    readonly property color colMuted: Theme.colMuted
    readonly property color colAccent: Theme.colAccent
    readonly property color colDim: Theme.colDim
    readonly property color colWarning: Theme.colWarning
    readonly property color colHover: Theme.colHover

    visible: open || cerrando
    color: "transparent"

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }

    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    focusable: open

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-power-menu"
    WlrLayershell.keyboardFocus: open
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    onOpenChanged: {
        if (open) {
            cerrarTimer.stop()
            cerrando = false
            seleccion = 0
            confirmarId = ""
            Qt.callLater(function() {
                backdrop.forceActiveFocus()
            })
        } else if (!cerrando) {
            seleccion = -1
            confirmarId = ""
            cerrando = true
            cerrarTimer.restart()
        }
    }

    function activar(indice) {
        if (indice < 0 || indice >= opciones.length)
            return

        var opcion = opciones[indice]

        if (opcion.confirmar && confirmarId !== opcion.id) {
            confirmarId = opcion.id
            seleccion = indice
            confirmTimer.restart()
            return
        }

        confirmarId = ""
        confirmTimer.stop()
        Quickshell.execDetached(opcion.comando)
        closeRequested()
    }

    function moverSeleccion(delta) {
        if (opciones.length === 0)
            return
        var siguiente = seleccion + delta
        if (siguiente < 0)
            siguiente = opciones.length - 1
        if (siguiente >= opciones.length)
            siguiente = 0
        seleccion = siguiente
    }

    Timer {
        id: cerrarTimer

        interval: 210
        repeat: false

        onTriggered: menu.cerrando = false
    }

    Timer {
        id: confirmTimer

        interval: 3000
        repeat: false

        onTriggered: menu.confirmarId = ""
    }

    Item {
        id: backdrop

        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: menu.closeRequested()
        Keys.onUpPressed: menu.moverSeleccion(-1)
        Keys.onDownPressed: menu.moverSeleccion(1)
        Keys.onReturnPressed: menu.activar(menu.seleccion)
        Keys.onEnterPressed: menu.activar(menu.seleccion)

        // Clic fuera del panel: cerrar
        MouseArea {
            anchors.fill: parent
            onClicked: menu.closeRequested()
        }

        // Zona recortada bajo la barra: la tarjeta se desliza desde detrás.
        Item {
            id: zonaDesplegable

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.topMargin: Ui.s(36) - Math.max(1, Ui.s(1))
            clip: true

        Rectangle {
            id: card

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.leftMargin: Ui.s(12)

            width: Math.min(Ui.s(310), parent.width - Ui.s(24))
            height: contenido.implicitHeight + Ui.s(32)

            color: Theme.colBar
            radius: Ui.s(2)

            opacity: menu.open ? 1 : 0
            scale: menu.open ? 1 : 0.97
            transformOrigin: Item.TopLeft

            transform: Translate {
                y: menu.open ? 0 : -(card.height + Ui.s(12))

                Behavior on y {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Behavior on opacity {
                NumberAnimation { duration: 140 }
            }

            Behavior on scale {
                NumberAnimation {
                    duration: 160
                    easing.type: Easing.OutCubic
                }
            }

            // Consumir clics dentro del panel
            MouseArea {
                anchors.fill: parent
            }

            // Bordes laterales e inferior (sin borde superior para quedar
            // unida a la barra superior).
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(1, Ui.s(1))
                color: menu.colLine
            }

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(1, Ui.s(1))
                color: menu.colLine
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Math.max(1, Ui.s(1))
                color: menu.colLine
            }

            ColumnLayout {
                id: contenido

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: Ui.s(16)
                anchors.rightMargin: Ui.s(16)
                anchors.topMargin: Ui.s(16)

                spacing: Ui.s(10)

                // Cabecera
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(8)

                    Rectangle {
                        Layout.preferredWidth: Ui.s(3)
                        Layout.preferredHeight: Ui.s(14)
                        color: menu.colAccent
                    }

                    Text {
                        text: "ENERGÍA // SISTEMA"
                        color: menu.colText
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(11)
                        font.letterSpacing: Ui.f(1.0)
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "YORHA // ESC"
                        color: menu.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(1.0)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Ui.s(1))
                    color: menu.colLine
                    opacity: 0.6
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(4)

                    Repeater {
                        model: menu.opciones

                        delegate: Rectangle {
                            id: fila

                            required property var modelData
                            required property int index

                            readonly property bool esSeleccionada: menu.seleccion === index
                            readonly property bool esperaConfirmar: menu.confirmarId === modelData.id
                            readonly property bool esPeligro: modelData.peligro || esperaConfirmar

                            Layout.fillWidth: true
                            Layout.preferredHeight: Ui.s(40)

                            color: esperaConfirmar
                                ? Theme.colPowerHover
                                : (filaPointer.containsMouse || esSeleccionada
                                    ? menu.colHover
                                    : "transparent")
                            radius: Ui.s(1)
                            border.width: Math.max(1, Ui.s(1))
                            border.color: esperaConfirmar
                                ? menu.colWarning
                                : (filaPointer.containsMouse || esSeleccionada
                                    ? menu.colAccent
                                    : "transparent")

                            Behavior on color {
                                ColorAnimation { duration: 110 }
                            }
                            Behavior on border.color {
                                ColorAnimation { duration: 110 }
                            }

                            // Marca lateral de selección
                            Rectangle {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: Ui.s(2)
                                height: Ui.s(20)

                                color: esperaConfirmar
                                    ? menu.colWarning
                                    : (esPeligro
                                        ? menu.colWarning
                                        : menu.colAccent)
                                opacity: filaPointer.containsMouse || fila.esSeleccionada
                                    ? 1
                                    : 0
                                Behavior on opacity {
                                    NumberAnimation { duration: 110 }
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Ui.s(12)
                                anchors.rightMargin: Ui.s(10)
                                spacing: Ui.s(8)

                                Text {
                                    text: fila.modelData.codigo
                                    color: fila.esSeleccionada
                                        ? menu.colAccent
                                        : menu.colDim
                                    font.family: Ui.fuente
                                    font.pixelSize: Ui.s(8)
                                    font.letterSpacing: Ui.f(0.5)
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Ui.s(1)

                                    Text {
                                        Layout.fillWidth: true
                                        text: fila.esperaConfirmar
                                            ? "CONFIRMAR // " + fila.modelData.etiqueta
                                            : fila.modelData.etiqueta
                                        color: fila.esperaConfirmar
                                            ? menu.colWarning
                                            : (fila.esSeleccionada
                                                ? menu.colText
                                                : menu.colMuted)
                                        font.family: Ui.fuente
                                        font.pixelSize: Ui.s(10)
                                        font.letterSpacing: Ui.f(0.8)
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: fila.esperaConfirmar
                                            ? "PULSA DE NUEVO PARA CONFIRMAR"
                                            : fila.modelData.descripcion
                                        color: menu.colDim
                                        font.family: Ui.fuente
                                        font.pixelSize: Ui.s(7)
                                        font.letterSpacing: Ui.f(0.6)
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            MouseArea {
                                id: filaPointer

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor

                                onEntered: menu.seleccion = fila.index
                                onClicked: menu.activar(fila.index)
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Ui.s(1))
                    color: menu.colLine
                    opacity: 0.45
                }

                Text {
                    Layout.fillWidth: true
                    text: "↑↓ SELECCIÓN · ENTER EJECUTAR"
                    color: menu.colDim
                    font.family: Ui.fuente
                    font.pixelSize: Ui.s(8)
                    font.letterSpacing: Ui.f(0.6)
                }
            }
        }
        }
    }
}
