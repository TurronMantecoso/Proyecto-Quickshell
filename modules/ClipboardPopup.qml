pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../components"

// Historial del portapapeles (cliphist) con estética YoRHa.
// Se abre con `qs ipc call clipboard toggle`.
PanelWindow {
    id: portapapeles

    property bool open: false
    property bool cerrando: false

    property string consulta: ""
    property int seleccionado: -1
    property var entradas: []

    readonly property var filtradas: {
        var q = consulta.trim().toLowerCase()
        if (q.length === 0)
            return entradas

        var salida = []
        for (var i = 0; i < entradas.length; ++i) {
            var e = entradas[i]
            if (e && String(e.previa).toLowerCase().indexOf(q) !== -1)
                salida.push(e)
        }
        return salida
    }

    signal closeRequested()

    onFiltradasChanged: {
        if (seleccionado >= filtradas.length)
            seleccionado = filtradas.length > 0 ? filtradas.length - 1 : -1
        else if (seleccionado < 0 && filtradas.length > 0)
            seleccionado = 0
    }

    // Paleta YoRHa
    readonly property color colBackground: Theme.colBackground
    readonly property color colPanel: Theme.colPanel
    readonly property color colLine: Theme.colLine
    readonly property color colSoftLine: Theme.colSoftLine
    readonly property color colText: Theme.colText
    readonly property color colMuted: Theme.colMuted
    readonly property color colAccent: Theme.colAccent
    readonly property color colDim: Theme.colDim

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
    WlrLayershell.namespace: "quickshell-clipboard"
    WlrLayershell.keyboardFocus: open
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    onOpenChanged: {
        if (open) {
            cerrarTimer.stop()
            cerrando = false
            consulta = ""
            seleccionado = 0
            entradas = []
            recargar()
            Qt.callLater(function() {
                buscador.forceActiveFocus()
            })
        } else if (!cerrando) {
            cerrando = true
            cerrarTimer.restart()
        }
    }

    function esBinaria(previa) {
        var p = String(previa || "")
        return /^\[\[\s*binary data/i.test(p) || /^\[binary/i.test(p)
    }

    function limpiarPrevia(previa) {
        if (esBinaria(previa))
            return "IMAGEN EN EL PORTAPAPELES"
        return String(previa || "").replace(/\s+/g, " ").trim()
    }

    function parsear(texto) {
        var lineas = String(texto || "").split("\n")
        var lista = []
        for (var i = 0; i < lineas.length; ++i) {
            var linea = lineas[i]
            if (!linea)
                continue
            var tab = linea.indexOf("\t")
            if (tab <= 0)
                continue
            var id = linea.slice(0, tab).trim()
            if (!/^\d+$/.test(id))
                continue
            var previa = linea.slice(tab + 1)
            lista.push({
                id: id,
                previa: previa,
                binaria: esBinaria(previa)
            })
        }
        entradas = lista
        if (seleccionado >= filtradas.length)
            seleccionado = filtradas.length > 0 ? filtradas.length - 1 : -1
        else if (seleccionado < 0 && filtradas.length > 0)
            seleccionado = 0
    }

    function recargar() {
        if (!cargador.running)
            cargador.running = true
    }

    function mover(delta) {
        if (filtradas.length === 0)
            return
        var siguiente = seleccionado + delta
        if (siguiente < 0)
            siguiente = filtradas.length - 1
        if (siguiente >= filtradas.length)
            siguiente = 0
        seleccionado = siguiente
        lista.positionViewAtIndex(siguiente, ListView.Contain)
    }

    function copiarSeleccion() {
        if (seleccionado < 0 || seleccionado >= filtradas.length)
            return
        var entrada = filtradas[seleccionado]
        if (!entrada)
            return
        copiador.command = [
            "sh", "-c",
            "cliphist decode " + entrada.id + " | wl-copy"
        ]
        copiador.running = true
        portapapeles.closeRequested()
    }

    function borrarSeleccion() {
        if (seleccionado < 0 || seleccionado >= filtradas.length)
            return
        var entrada = filtradas[seleccionado]
        if (!entrada)
            return
        borrador.command = [
            "sh", "-c",
            "cliphist list | awk -v id=" + entrada.id
                + " -F '\\t' '$1==id' | cliphist delete"
        ]
        borrador.running = true
    }

    function vaciar() {
        borrador.command = ["cliphist", "wipe"]
        borrador.running = true
    }

    Process {
        id: cargador

        command: ["cliphist", "list"]

        stdout: StdioCollector {
            onStreamFinished: portapapeles.parsear(text)
        }
    }

    Process {
        id: copiador
    }

    Process {
        id: borrador

        onRunningChanged: {
            if (!running)
                portapapeles.recargar()
        }
    }

    Timer {
        id: cerrarTimer

        interval: 210
        repeat: false

        onTriggered: portapapeles.cerrando = false
    }

    Item {
        id: backdrop

        anchors.fill: parent

        // Fondo atenuado; clic fuera cierra
        Rectangle {
            anchors.fill: parent
            color: Theme.colScrim
        }

        MouseArea {
            anchors.fill: parent
            onClicked: portapapeles.closeRequested()
        }

        Rectangle {
            id: tarjeta

            anchors.centerIn: parent

            width: Math.min(Ui.s(560), parent.width - Ui.s(48))
            height: Math.min(Ui.s(540), parent.height - Ui.s(96))

            color: portapapeles.colBackground
            radius: Ui.s(2)
            border.width: Math.max(1, Ui.s(1))
            border.color: portapapeles.colLine

            opacity: portapapeles.open ? 1 : 0
            scale: portapapeles.open ? 1 : 0.97
            transformOrigin: Item.Center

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

            // Trazo de acento superior
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left

                width: Ui.s(72)
                height: Math.max(1, Ui.s(2))

                color: portapapeles.colAccent
            }

            ColumnLayout {
                id: contenido

                anchors.fill: parent
                anchors.leftMargin: Ui.s(16)
                anchors.rightMargin: Ui.s(16)
                anchors.topMargin: Ui.s(16)
                anchors.bottomMargin: Ui.s(14)

                spacing: Ui.s(10)

                // Cabecera
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(8)

                    Rectangle {
                        Layout.preferredWidth: Ui.s(3)
                        Layout.preferredHeight: Ui.s(14)
                        color: portapapeles.colAccent
                    }

                    Text {
                        text: "PORTAPAPELES // HISTORIAL"
                        color: portapapeles.colText
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(11)
                        font.letterSpacing: Ui.f(1.0)
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "YORHA // ESC"
                        color: portapapeles.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(1.0)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Ui.s(1))
                    color: portapapeles.colLine
                    opacity: 0.6
                }

                // Búsqueda
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Ui.s(34)

                    color: portapapeles.colPanel
                    radius: Ui.s(1)
                    border.width: Math.max(1, Ui.s(1))
                    border.color: buscador.activeFocus
                        ? portapapeles.colAccent
                        : portapapeles.colSoftLine

                    Behavior on border.color {
                        ColorAnimation { duration: 110 }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Ui.s(10)
                        anchors.rightMargin: Ui.s(10)
                        spacing: Ui.s(8)

                        Text {
                            text: "›"
                            color: portapapeles.colAccent
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(12)
                            font.bold: true
                        }

                        TextInput {
                            id: buscador

                            Layout.fillWidth: true
                            verticalAlignment: TextInput.AlignVCenter
                            color: portapapeles.colText
                            selectionColor: portapapeles.colAccent
                            selectedTextColor: portapapeles.colBackground
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(10)
                            font.letterSpacing: Ui.f(0.5)
                            clip: true
                            selectByMouse: true

                            Text {
                                visible: buscador.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: "BUSCAR EN EL HISTORIAL…"
                                color: portapapeles.colDim
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(10)
                                font.letterSpacing: Ui.f(0.5)
                            }

                            onTextChanged: {
                                portapapeles.consulta = text
                                if (portapapeles.filtradas.length > 0)
                                    portapapeles.seleccionado = 0
                            }

                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Escape) {
                                    event.accepted = true
                                    portapapeles.closeRequested()
                                } else if (event.key === Qt.Key_Up) {
                                    event.accepted = true
                                    portapapeles.mover(-1)
                                } else if (event.key === Qt.Key_Down) {
                                    event.accepted = true
                                    portapapeles.mover(1)
                                } else if (event.key === Qt.Key_Return
                                        || event.key === Qt.Key_Enter) {
                                    event.accepted = true
                                    portapapeles.copiarSeleccion()
                                } else if (event.key === Qt.Key_Delete
                                        && (event.modifiers & Qt.ControlModifier)
                                        && (event.modifiers & Qt.ShiftModifier)) {
                                    event.accepted = true
                                    portapapeles.vaciar()
                                } else if (event.key === Qt.Key_Delete
                                        && (event.modifiers & Qt.ControlModifier)) {
                                    event.accepted = true
                                    portapapeles.borrarSeleccion()
                                }
                            }
                        }

                        Text {
                            visible: portapapeles.consulta.length > 0
                            text: portapapeles.filtradas.length + " / "
                                + portapapeles.entradas.length
                            color: portapapeles.colDim
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.5)
                        }
                    }
                }

                // Lista del historial
                ListView {
                    id: lista

                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    clip: true
                    spacing: Ui.s(4)
                    model: portapapeles.filtradas
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.VerticalFlick

                    delegate: Rectangle {
                        id: fila

                        required property var modelData
                        required property int index

                        readonly property bool seleccionada: index
                            === portapapeles.seleccionado

                        width: lista.width
                        height: Ui.s(38)

                        color: seleccionada
                            ? Theme.colHover
                            : (filaPointer.containsMouse
                                ? Theme.colPanel
                                : "transparent")
                        radius: Ui.s(1)
                        border.width: Math.max(1, Ui.s(1))
                        border.color: seleccionada
                            ? portapapeles.colAccent
                            : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: 100 }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: 100 }
                        }

                        // Marca lateral
                        Rectangle {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: Ui.s(2)
                            height: Math.max(2, parent.height - Ui.s(14))
                            color: portapapeles.colAccent
                            opacity: fila.seleccionada ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation { duration: 100 }
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Ui.s(10)
                            anchors.rightMargin: Ui.s(10)
                            spacing: Ui.s(10)

                            Text {
                                Layout.preferredWidth: Ui.s(22)
                                text: {
                                    var n = fila.index + 1
                                    return n < 10 ? "0" + n : String(n)
                                }
                                color: fila.seleccionada
                                    ? portapapeles.colAccent
                                    : portapapeles.colDim
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(8)
                                font.letterSpacing: Ui.f(0.5)
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                text: portapapeles.limpiarPrevia(fila.modelData.previa)
                                color: fila.seleccionada
                                    ? portapapeles.colText
                                    : portapapeles.colMuted
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(10)
                                font.letterSpacing: Ui.f(0.4)
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Rectangle {
                                visible: fila.modelData.binaria
                                Layout.preferredWidth: Ui.s(30)
                                Layout.preferredHeight: Ui.s(16)
                                radius: Ui.s(1)
                                color: "transparent"
                                border.width: Math.max(1, Ui.s(1))
                                border.color: portapapeles.colSoftLine

                                Text {
                                    anchors.centerIn: parent
                                    text: "IMG"
                                    color: portapapeles.colAccent
                                    font.family: Ui.fuente
                                    font.pixelSize: Ui.s(7)
                                    font.letterSpacing: Ui.f(0.5)
                                }
                            }
                        }

                        MouseArea {
                            id: filaPointer

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor

                            onEntered: portapapeles.seleccionado = fila.index
                            onClicked: portapapeles.copiarSeleccion()
                        }
                    }

                    // Estado vacío
                    Text {
                        anchors.centerIn: parent
                        visible: !cargador.running
                            && portapapeles.filtradas.length === 0
                        text: portapapeles.entradas.length === 0
                            ? "HISTORIAL VACÍO"
                            : "SIN COINCIDENCIAS"
                        color: portapapeles.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(0.8)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Ui.s(1))
                    color: portapapeles.colLine
                    opacity: 0.45
                }

                // Pie
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(8)

                    Text {
                        Layout.fillWidth: true
                        text: "↑↓ NAVEGAR · ENTER COPIAR · CTRL+SUPR BORRAR"
                        color: portapapeles.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(8)
                        font.letterSpacing: Ui.f(0.5)
                        elide: Text.ElideRight
                    }

                    Text {
                        text: portapapeles.entradas.length + " ELEMENTOS"
                        color: portapapeles.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(8)
                        font.letterSpacing: Ui.f(0.6)
                    }
                }
            }
        }
    }
}
