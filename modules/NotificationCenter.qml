pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import "../components"

// Centro de notificaciones (historial) estilo YoRHa.
// Se abre al hacer clic en la campana de la barra.
PanelWindow {
    id: centro

    property bool open: false
    property bool cerrando: false
    property var notificaciones: []
    property int noLeidas: 0
    property bool noMolestar: false
    property int maxVisibles: 360

    property var ahora: Date.now()

    readonly property int total: notificaciones.length

    signal closeRequested()
    signal dismissRequested(var notif)
    signal clearRequested()
    signal noMolestarRequested(bool valor)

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
    WlrLayershell.namespace: "quickshell-notification-center"
    WlrLayershell.keyboardFocus: open
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    onOpenChanged: {
        if (open) {
            cerrarTimer.stop()
            cerrando = false
            ahora = Date.now()
        } else if (!cerrando) {
            cerrando = true
            cerrarTimer.restart()
        }
    }

    onNotificacionesChanged: ahora = Date.now()

    function textoRelativo(ts) {
        var seg = Math.max(0, Math.floor((ahora - ts) / 1000))
        if (seg < 45)
            return "AHORA"
        var min = Math.floor(seg / 60)
        if (min < 60)
            return "HACE " + Math.max(1, min) + " MIN"
        var horas = Math.floor(min / 60)
        if (horas < 24)
            return "HACE " + horas + " H"
        var dias = Math.floor(horas / 24)
        return "HACE " + dias + " D"
    }

    Timer {
        id: relojRelativo

        interval: 30000
        repeat: true
        running: centro.open

        onTriggered: centro.ahora = Date.now()
    }

    Timer {
        id: cerrarTimer

        interval: 210
        repeat: false

        onTriggered: centro.cerrando = false
    }

    Item {
        id: backdrop

        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: centro.closeRequested()

        // Clic fuera del panel: cerrar
        MouseArea {
            anchors.fill: parent
            onClicked: centro.closeRequested()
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
            anchors.right: parent.right
            anchors.rightMargin: Ui.s(12)

            width: Math.min(Ui.s(348), parent.width - Ui.s(24))
            height: contenido.implicitHeight + Ui.s(32)

            color: Theme.colBar
            radius: Ui.s(2)

            opacity: centro.open ? 1 : 0
            scale: centro.open ? 1 : 0.97
            transformOrigin: Item.TopRight

            transform: Translate {
                y: centro.open ? 0 : -(card.height + Ui.s(12))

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
                color: centro.colLine
            }

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(1, Ui.s(1))
                color: centro.colLine
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Math.max(1, Ui.s(1))
                color: centro.colLine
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
                        color: centro.colAccent
                    }

                    Text {
                        text: "NOTIFICACIONES // REGISTRO"
                        color: centro.colText
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(11)
                        font.letterSpacing: Ui.f(1.0)
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "YORHA // ESC"
                        color: centro.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(1.0)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Ui.s(1))
                    color: centro.colLine
                    opacity: 0.6
                }

                // Contador y acción de limpiar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(8)

                    Text {
                        Layout.fillWidth: true
                        text: centro.total === 0
                            ? "SIN REGISTROS"
                            : centro.total + (centro.total === 1 ? " NOTIFICACIÓN" : " NOTIFICACIONES")
                        color: centro.colMuted
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(0.8)
                    }

                    // Botón de no molestar
                    Rectangle {
                        id: botonNoMolestar

                        Layout.preferredWidth: textoNoMolestar.implicitWidth + Ui.s(14)
                        Layout.preferredHeight: Ui.s(22)
                        radius: Ui.s(1)
                        color: centro.noMolestar
                            ? Theme.colHoverDeep
                            : (noMolestarPointer.containsMouse ? Theme.colHover : "transparent")
                        border.width: Math.max(1, Ui.s(1))
                        border.color: centro.noMolestar || noMolestarPointer.containsMouse
                            ? centro.colAccent
                            : centro.colSoftLine

                        Behavior on color {
                            ColorAnimation { duration: 120 }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: 120 }
                        }

                        Text {
                            id: textoNoMolestar

                            anchors.centerIn: parent
                            text: centro.noMolestar ? "NO MOLESTAR · ON" : "NO MOLESTAR"
                            color: centro.noMolestar
                                ? centro.colText
                                : (noMolestarPointer.containsMouse
                                    ? centro.colText
                                    : centro.colMuted)
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.6)

                            Behavior on color {
                                ColorAnimation { duration: 120 }
                            }
                        }

                        MouseArea {
                            id: noMolestarPointer

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: centro.noMolestarRequested(!centro.noMolestar)
                        }
                    }

                    Rectangle {
                        id: botonLimpiar

                        visible: centro.total > 0
                        Layout.preferredWidth: textoLimpiar.implicitWidth + Ui.s(14)
                        Layout.preferredHeight: Ui.s(22)
                        radius: Ui.s(1)
                        color: limpiarPointer.containsMouse ? Theme.colHover : "transparent"
                        border.width: Math.max(1, Ui.s(1))
                        border.color: limpiarPointer.containsMouse
                            ? centro.colAccent
                            : centro.colSoftLine

                        Behavior on color {
                            ColorAnimation { duration: 120 }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: 120 }
                        }

                        Text {
                            id: textoLimpiar

                            anchors.centerIn: parent
                            text: "LIMPIAR TODO"
                            color: limpiarPointer.containsMouse
                                ? centro.colText
                                : centro.colMuted
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.6)

                            Behavior on color {
                                ColorAnimation { duration: 120 }
                            }
                        }

                        MouseArea {
                            id: limpiarPointer

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: centro.clearRequested()
                        }
                    }
                }

                // Lista o estado vacío
                ListView {
                    id: lista

                    Layout.fillWidth: true
                    Layout.preferredHeight: centro.total === 0
                        ? Ui.s(86)
                        : Math.min(contentHeight, Ui.s(centro.maxVisibles))
                    clip: true
                    spacing: Ui.s(6)
                    boundsBehavior: Flickable.StopAtBounds
                    model: centro.notificaciones

                    delegate: Rectangle {
                        id: fila

                        required property var modelData
                        readonly property var notif: modelData.notif

                        width: lista.width
                        height: filaContenido.implicitHeight + Ui.s(16)

                        color: centro.colPanel
                        radius: Ui.s(2)
                        border.width: Math.max(1, Ui.s(1))
                        border.color: centro.colSoftLine

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Ui.s(2)
                            color: fila.notif.urgency === NotificationUrgency.Critical
                                ? centro.colWarning
                                : fila.notif.urgency === NotificationUrgency.Low
                                    ? centro.colDim
                                    : centro.colAccent
                        }

                        ColumnLayout {
                            id: filaContenido

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.leftMargin: Ui.s(12)
                            anchors.rightMargin: Ui.s(10)
                            anchors.topMargin: Ui.s(8)
                            spacing: Ui.s(3)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Ui.s(6)

                                Text {
                                    Layout.fillWidth: true
                                    text: (Ui.unaLinea(fila.notif.appName) || "SISTEMA").toUpperCase()
                                    color: centro.colMuted
                                    font.family: Ui.fuente
                                    font.pixelSize: Ui.s(8)
                                    font.letterSpacing: Ui.f(1.0)
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    wrapMode: Text.NoWrap
                                }

                                Text {
                                    text: centro.textoRelativo(fila.modelData.recibida)
                                    color: centro.colDim
                                    font.family: Ui.fuente
                                    font.pixelSize: Ui.s(8)
                                    font.letterSpacing: Ui.f(0.5)
                                }

                                Rectangle {
                                    Layout.preferredWidth: Ui.s(18)
                                    Layout.preferredHeight: Ui.s(18)
                                    radius: Ui.s(1)
                                    color: descartarPointer.containsMouse
                                        ? Theme.colHover
                                        : "transparent"

                                    Behavior on color {
                                        ColorAnimation { duration: 100 }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "×"
                                        color: descartarPointer.containsMouse
                                            ? centro.colText
                                            : centro.colDim
                                        font.family: Ui.fuente
                                        font.pixelSize: Ui.s(12)
                                    }

                                    MouseArea {
                                        id: descartarPointer

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: centro.dismissRequested(fila.notif)
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: Ui.unaLinea(fila.notif.summary) || "(sin título)"
                                color: centro.colText
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(11)
                                font.letterSpacing: Ui.f(0.4)
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                wrapMode: Text.NoWrap
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: Ui.unaLinea(fila.notif.body)
                                color: centro.colMuted
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(9)
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                wrapMode: Text.NoWrap
                            }

                            // Acciones de la notificación (si las ofrece la app)
                            RowLayout {
                                Layout.fillWidth: true
                                visible: (fila.notif.actions ? fila.notif.actions.length : 0) > 0
                                spacing: Ui.s(6)

                                Repeater {
                                    model: fila.notif.actions ?? []

                                    delegate: Rectangle {
                                        id: accion

                                        required property var modelData

                                        Layout.preferredWidth: textoAccion.implicitWidth + Ui.s(14)
                                        Layout.preferredHeight: Ui.s(22)
                                        radius: Ui.s(1)
                                        color: accionPointer.containsMouse
                                            ? Theme.colHover
                                            : "transparent"
                                        border.width: Math.max(1, Ui.s(1))
                                        border.color: accionPointer.containsMouse
                                            ? centro.colAccent
                                            : centro.colSoftLine

                                        Behavior on color {
                                            ColorAnimation { duration: 120 }
                                        }
                                        Behavior on border.color {
                                            ColorAnimation { duration: 120 }
                                        }

                                        Text {
                                            id: textoAccion

                                            anchors.centerIn: parent
                                            text: accion.modelData.text
                                            color: accionPointer.containsMouse
                                                ? centro.colText
                                                : centro.colMuted
                                            font.family: Ui.fuente
                                            font.pixelSize: Ui.s(8)
                                            font.letterSpacing: Ui.f(0.5)
                                        }

                                        MouseArea {
                                            id: accionPointer

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: accion.modelData.invoke()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Estado vacío
                    Item {
                        visible: centro.total === 0
                        width: lista.width
                        height: Ui.s(86)

                        Column {
                            anchors.centerIn: parent
                            spacing: Ui.s(6)

                            Image {
                                anchors.horizontalCenter: parent.horizontalCenter
                                source: Qt.resolvedUrl("../assets/icons/bell.svg")
                                sourceSize.width: Ui.s(22)
                                sourceSize.height: Ui.s(22)
                                width: Ui.s(22)
                                height: Ui.s(22)
                                opacity: 0.7
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "SIN NOTIFICACIONES"
                                color: centro.colDim
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(9)
                                font.letterSpacing: Ui.f(1.0)
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Ui.s(1))
                    color: centro.colLine
                    opacity: 0.45
                }

                Text {
                    Layout.fillWidth: true
                    text: centro.noLeidas > 0
                        ? centro.noLeidas + " SIN LEER"
                        : "BANDEJA AL DÍA"
                    color: centro.colDim
                    font.family: Ui.fuente
                    font.pixelSize: Ui.s(8)
                    font.letterSpacing: Ui.f(0.8)
                }
            }
        }
        }
    }
}
