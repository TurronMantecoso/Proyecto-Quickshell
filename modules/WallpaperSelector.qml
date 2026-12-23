pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../components"

// Selector nativo de fondos de pantalla con estética YoRHa.
// Lee la carpeta configurada en waypaper y aplica imágenes con awww o vídeos
// con mpvpaper a través de scripts/wallpaper-set, manteniendo waypaper como
// fuente de verdad. Se abre con `qs ipc call wallpaper toggle`.
PanelWindow {
    id: selector

    property bool open: false
    property bool cerrando: false

    // Estado actual de waypaper, recibido desde shell.qml.
    property var entradasActuales: []
    property string backendActual: ""

    // Estado del selector.
    property var fondos: []
    property string consulta: ""
    property string filtro: "todo"
    property int seleccionado: -1
    property bool cargando: false
    property bool aplicando: false
    property string error: ""
    property string errorAplicar: ""

    signal closeRequested()
    signal wallpaperChanged()

    readonly property int totalImagenes: {
        var n = 0
        for (var i = 0; i < fondos.length; ++i) {
            if (fondos[i] && fondos[i].kind === "image")
                ++n
        }
        return n
    }

    readonly property int totalVideos: {
        var n = 0
        for (var i = 0; i < fondos.length; ++i) {
            if (fondos[i] && fondos[i].kind === "video")
                ++n
        }
        return n
    }

    readonly property var filtrados: {
        var q = consulta.trim().toLowerCase()
        var salida = []
        for (var i = 0; i < fondos.length; ++i) {
            var fondo = fondos[i]
            if (!fondo)
                continue
            if (filtro === "image" && fondo.kind !== "image")
                continue
            if (filtro === "video" && fondo.kind !== "video")
                continue
            if (q.length > 0) {
                var texto = (String(fondo.name) + " " + String(fondo.path)).toLowerCase()
                if (texto.indexOf(q) === -1)
                    continue
            }
            salida.push(fondo)
        }
        return salida
    }

    readonly property int columnas: Math.max(
        3,
        Math.min(5, Math.floor(width / Ui.s(150)))
    )

    readonly property string nombreActual: {
        var ruta = rutaActual()
        if (ruta.length === 0)
            return ""
        var partes = ruta.split("/")
        return partes[partes.length - 1]
    }

    onFiltradosChanged: {
        if (seleccionado >= filtrados.length)
            seleccionado = filtrados.length > 0 ? filtrados.length - 1 : -1
        else if (seleccionado < 0 && filtrados.length > 0)
            seleccionado = 0
    }

    onEntradasActualesChanged: {
        if (open && !aplicando && fondos.length > 0)
            seleccionarActual()
    }

    onOpenChanged: {
        if (open) {
            cerrarTimer.stop()
            cerrando = false
            consulta = ""
            buscador.text = ""
            filtro = "todo"
            error = ""
            errorAplicar = ""
            aplicando = false
            fondos = []
            seleccionado = -1
            recargar()
            Qt.callLater(function() {
                buscador.forceActiveFocus()
            })
        } else if (!cerrando) {
            cerrando = true
            cerrarTimer.restart()
        }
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
    readonly property color colHover: Theme.colHover
    readonly property color colWarning: Theme.colWarningText

    function rutaArchivo(ruta) {
        var texto = String(ruta || "")
        if (texto.length === 0)
            return ""
        var partes = texto.split("/")
        for (var i = 0; i < partes.length; ++i)
            partes[i] = encodeURIComponent(partes[i])
        return "file://" + partes.join("/")
    }

    function rutaActual() {
        var lista = entradasActuales || []
        for (var i = 0; i < lista.length; ++i) {
            if (String(lista[i].monitor || "") === "All" && lista[i].wallpaper)
                return String(lista[i].wallpaper)
        }
        if (lista.length > 0 && lista[0].wallpaper)
            return String(lista[0].wallpaper)
        return ""
    }

    function esActual(ruta) {
        var lista = entradasActuales || []
        var texto = String(ruta || "")
        for (var i = 0; i < lista.length; ++i) {
            if (String(lista[i].wallpaper || "") === texto)
                return true
        }
        return false
    }

    function contarFiltro(id) {
        if (id === "image")
            return totalImagenes
        if (id === "video")
            return totalVideos
        return fondos.length
    }

    function parsearFondos(texto) {
        try {
            var datos = JSON.parse(String(texto || "[]"))
            if (!Array.isArray(datos))
                throw new Error("formato inesperado")

            var lista = []
            for (var i = 0; i < datos.length; ++i) {
                var entrada = datos[i] || {}
                if (!entrada.path)
                    continue
                lista.push({
                    path: String(entrada.path),
                    name: String(entrada.name || String(entrada.path).split("/").pop()),
                    kind: String(entrada.kind || "image"),
                    thumb: String(entrada.thumb || "")
                })
            }
            fondos = lista
            seleccionarActual()
        } catch (e) {
            fondos = []
            seleccionado = -1
            error = "NO SE PUDO LEER LA CARPETA DE FONDOS"
        }
    }

    function recargar() {
        if (listado.running)
            return
        cargando = true
        error = ""
        listado.running = true
    }

    function seleccionarActual() {
        if (filtrados.length === 0) {
            seleccionado = -1
            return
        }
        var actual = rutaActual()
        var indice = 0
        if (actual.length > 0) {
            for (var i = 0; i < filtrados.length; ++i) {
                if (String(filtrados[i].path) === actual) {
                    indice = i
                    break
                }
            }
        }
        seleccionado = indice
        Qt.callLater(function() {
            if (selector.seleccionado >= 0)
                rejilla.positionViewAtIndex(selector.seleccionado, GridView.Contain)
        })
    }

    function moverSeleccion(delta) {
        if (filtrados.length === 0)
            return
        var siguiente = seleccionado + delta
        if (siguiente < 0)
            siguiente = 0
        if (siguiente >= filtrados.length)
            siguiente = filtrados.length - 1
        seleccionado = siguiente
        rejilla.positionViewAtIndex(seleccionado, GridView.Contain)
    }

    function cambiarFiltro(valor) {
        if (filtro === valor)
            return
        filtro = valor
        if (filtrados.length > 0)
            seleccionado = 0
        else
            seleccionado = -1
        rejilla.positionViewAtBeginning()
    }

    function aplicarSeleccion() {
        if (seleccionado < 0 || seleccionado >= filtrados.length)
            return
        aplicar(filtrados[seleccionado])
    }

    function aplicar(fondo) {
        if (!fondo || aplicando)
            return
        aplicando = true
        error = ""
        errorAplicar = ""
        aplicarProceso.command = [
            Quickshell.shellPath("scripts/wallpaper-set"),
            String(fondo.path)
        ]
        aplicarProceso.running = true
    }

    function cerrar() {
        if (!aplicando)
            closeRequested()
    }

    Process {
        id: listado

        command: [Quickshell.shellPath("scripts/wallpaper-list")]

        stdout: StdioCollector {
            onStreamFinished: selector.parsearFondos(text)
        }

        stderr: StdioCollector {
            id: errorListado
            waitForEnd: true

            onStreamFinished: {
                var textoError = String(text || "").trim()
                if (textoError.length > 0)
                    selector.error = textoError
            }
        }

        onExited: {
            selector.cargando = false
            if (exitCode !== 0 && selector.error.length === 0)
                selector.error = "NO SE PUDO LEER LA CARPETA DE FONDOS"
        }
    }

    Process {
        id: aplicarProceso

        stderr: StdioCollector {
            id: errorAplicarTexto
            waitForEnd: true

            onStreamFinished: {
                var textoError = String(text || "").trim()
                if (textoError.length > 0) {
                    selector.errorAplicar = textoError
                    if (!selector.aplicando && selector.error.length > 0)
                        selector.error = textoError
                }
            }
        }

        onExited: {
            selector.aplicando = false
            if (exitCode === 0) {
                selector.error = ""
                selector.wallpaperChanged()
                selector.closeRequested()
            } else {
                selector.error = selector.errorAplicar.length > 0
                    ? selector.errorAplicar
                    : "NO SE PUDO APLICAR EL FONDO"
            }
        }
    }

    Timer {
        id: cerrarTimer

        interval: 210
        repeat: false

        onTriggered: selector.cerrando = false
    }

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
    WlrLayershell.namespace: "quickshell-wallpaper"
    WlrLayershell.keyboardFocus: open
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    Item {
        id: backdrop

        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: selector.cerrar()

        Rectangle {
            anchors.fill: parent
            color: Theme.colScrim
        }

        MouseArea {
            anchors.fill: parent
            onClicked: selector.cerrar()
        }

        Rectangle {
            id: tarjeta

            anchors.centerIn: parent

            width: Math.min(Ui.s(880), parent.width - Ui.s(48))
            height: Math.min(Ui.s(620), parent.height - Ui.s(96))

            color: selector.colBackground
            radius: Ui.s(2)
            border.width: Math.max(1, Ui.s(1))
            border.color: selector.colLine

            opacity: selector.open ? 1 : 0
            scale: selector.open ? 1 : 0.97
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

                color: selector.colAccent
            }

            ColumnLayout {
                id: contenido

                anchors.fill: parent
                anchors.leftMargin: Ui.s(16)
                anchors.rightMargin: Ui.s(16)
                anchors.topMargin: Ui.s(16)
                anchors.bottomMargin: Ui.s(14)

                spacing: Ui.s(9)

                // Cabecera
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(8)

                    Rectangle {
                        Layout.preferredWidth: Ui.s(3)
                        Layout.preferredHeight: Ui.s(14)
                        color: selector.colAccent
                    }

                    Text {
                        text: "FONDOS // BIBLIOTECA"
                        color: selector.colText
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(11)
                        font.letterSpacing: Ui.f(1.0)
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "YORHA // ESC"
                        color: selector.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(1.0)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Ui.s(1))
                    color: selector.colLine
                    opacity: 0.6
                }

                // Estado actual de waypaper
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(8)

                    Text {
                        Layout.fillWidth: true
                        text: selector.nombreActual.length > 0
                            ? "ACTUAL // " + selector.nombreActual
                            : "SIN FONDO ACTUAL"
                        color: selector.colMuted
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(0.4)
                        elide: Text.ElideMiddle
                    }

                    Text {
                        text: "BACKEND // " + (selector.backendActual.length > 0
                            ? selector.backendActual.toUpperCase()
                            : "—")
                        color: selector.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(8)
                        font.letterSpacing: Ui.f(0.6)
                    }
                }

                // Búsqueda
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Ui.s(34)

                    color: selector.colPanel
                    radius: Ui.s(1)
                    border.width: Math.max(1, Ui.s(1))
                    border.color: buscador.activeFocus
                        ? selector.colAccent
                        : selector.colSoftLine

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
                            color: selector.colAccent
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(12)
                            font.bold: true
                        }

                        TextInput {
                            id: buscador

                            Layout.fillWidth: true
                            verticalAlignment: TextInput.AlignVCenter
                            color: selector.colText
                            selectionColor: selector.colAccent
                            selectedTextColor: selector.colBackground
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(10)
                            font.letterSpacing: Ui.f(0.5)
                            clip: true
                            selectByMouse: true

                            Text {
                                visible: buscador.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: "BUSCAR FONDOS…"
                                color: selector.colDim
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(10)
                                font.letterSpacing: Ui.f(0.5)
                            }

                            onTextEdited: {
                                selector.consulta = text
                                selector.seleccionado = selector.filtrados.length > 0 ? 0 : -1
                                rejilla.positionViewAtBeginning()
                            }

                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Escape) {
                                    event.accepted = true
                                    selector.cerrar()
                                } else if (event.key === Qt.Key_Return
                                        || event.key === Qt.Key_Enter) {
                                    event.accepted = true
                                    selector.aplicarSeleccion()
                                } else if (event.key === Qt.Key_Up) {
                                    event.accepted = true
                                    selector.moverSeleccion(-selector.columnas)
                                } else if (event.key === Qt.Key_Down) {
                                    event.accepted = true
                                    selector.moverSeleccion(selector.columnas)
                                } else if (event.key === Qt.Key_Left) {
                                    event.accepted = true
                                    selector.moverSeleccion(-1)
                                } else if (event.key === Qt.Key_Right) {
                                    event.accepted = true
                                    selector.moverSeleccion(1)
                                } else if (event.key === Qt.Key_F5) {
                                    event.accepted = true
                                    if (!selector.aplicando)
                                        selector.recargar()
                                }
                            }
                        }

                        Text {
                            visible: selector.consulta.length > 0
                            text: selector.filtrados.length + " / " + selector.fondos.length
                            color: selector.colDim
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.5)
                        }
                    }
                }

                // Filtros y recarga
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(6)

                    Repeater {
                        model: [
                            { id: "todo", etiqueta: "TODO" },
                            { id: "image", etiqueta: "IMÁGENES" },
                            { id: "video", etiqueta: "VÍDEOS" }
                        ]

                        delegate: Rectangle {
                            required property var modelData

                            readonly property bool activo: selector.filtro === modelData.id

                            Layout.preferredWidth: textoFiltro.implicitWidth + Ui.s(14)
                            Layout.preferredHeight: Ui.s(20)
                            radius: Ui.s(1)
                            color: activo
                                ? Theme.colHoverDeep
                                : (filtroPointer.containsMouse
                                    ? selector.colHover
                                    : "transparent")
                            border.width: Math.max(1, Ui.s(1))
                            border.color: activo
                                ? selector.colAccent
                                : selector.colSoftLine

                            Behavior on color {
                                ColorAnimation { duration: 100 }
                            }

                            Text {
                                id: textoFiltro

                                anchors.centerIn: parent
                                text: modelData.etiqueta + " "
                                    + selector.contarFiltro(modelData.id)
                                color: activo ? selector.colText : selector.colDim
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(8)
                                font.letterSpacing: Ui.f(0.5)
                            }

                            MouseArea {
                                id: filtroPointer

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!selector.aplicando)
                                        selector.cambiarFiltro(modelData.id)
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        Layout.preferredWidth: textoRecargar.implicitWidth + Ui.s(14)
                        Layout.preferredHeight: Ui.s(20)
                        radius: Ui.s(1)
                        color: recargarPointer.containsMouse
                            ? selector.colHover
                            : "transparent"
                        border.width: Math.max(1, Ui.s(1))
                        border.color: recargarPointer.containsMouse
                            ? selector.colAccent
                            : selector.colSoftLine

                        Text {
                            id: textoRecargar

                            anchors.centerIn: parent
                            text: selector.cargando ? "CARGANDO…" : "RECARGAR"
                            color: selector.cargando
                                ? selector.colAccent
                                : selector.colMuted
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.5)
                        }

                        MouseArea {
                            id: recargarPointer

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!selector.aplicando)
                                    selector.recargar()
                            }
                        }
                    }
                }

                // Rejilla de fondos
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    GridView {
                        id: rejilla

                        anchors.fill: parent

                        clip: true
                        cellWidth: width / selector.columnas
                        cellHeight: Math.round(
                            (cellWidth - Ui.s(8)) * 9 / 16
                        ) + Ui.s(34)
                        model: selector.filtrados
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: contentHeight > height
                        flow: GridView.FlowLeftToRight

                        delegate: Rectangle {
                            id: tarjetaFondo

                            required property var modelData
                            required property int index

                            readonly property bool seleccionado: index === selector.seleccionado
                            readonly property bool actual: selector.esActual(modelData.path)

                            width: rejilla.cellWidth
                            height: rejilla.cellHeight

                            color: seleccionado
                                ? selector.colHover
                                : (fondoPointer.containsMouse
                                    ? Theme.colPanelAlt
                                    : "transparent")
                            radius: Ui.s(1)
                            border.width: Math.max(1, Ui.s(1))
                            border.color: seleccionado
                                ? selector.colAccent
                                : (actual
                                    ? selector.colLine
                                    : (fondoPointer.containsMouse
                                        ? selector.colLine
                                        : "transparent"))

                            Behavior on color {
                                ColorAnimation { duration: 90 }
                            }
                            Behavior on border.color {
                                ColorAnimation { duration: 90 }
                            }

                            Column {
                                anchors.fill: parent
                                anchors.margins: Ui.s(4)
                                spacing: Ui.s(4)

                                Rectangle {
                                    id: miniatura

                                    width: parent.width
                                    height: Math.round(width * 9 / 16)
                                    color: Theme.colPanel
                                    clip: true

                                    Image {
                                        id: imagenMiniatura

                                        anchors.fill: parent
                                        source: tarjetaFondo.modelData.thumb.length > 0
                                            ? selector.rutaArchivo(tarjetaFondo.modelData.thumb)
                                            : ""
                                        sourceSize.width: Ui.s(240)
                                        sourceSize.height: Ui.s(135)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        visible: status === Image.Ready
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: imagenMiniatura.status !== Image.Ready
                                        text: tarjetaFondo.modelData.kind === "video"
                                            ? "VÍDEO"
                                            : "IMAGEN"
                                        color: selector.colDim
                                        font.family: Ui.fuente
                                        font.pixelSize: Ui.s(8)
                                        font.letterSpacing: Ui.f(0.6)
                                    }

                                    // Insignia de vídeo
                                    Rectangle {
                                        visible: tarjetaFondo.modelData.kind === "video"
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: Ui.s(4)

                                        width: textoVideo.implicitWidth + Ui.s(8)
                                        height: Ui.s(14)
                                        radius: Ui.s(1)
                                        color: "#CC171717"
                                        border.width: Math.max(1, Ui.s(1))
                                        border.color: selector.colSoftLine

                                        Text {
                                            id: textoVideo

                                            anchors.centerIn: parent
                                            text: "VID"
                                            color: selector.colAccent
                                            font.family: Ui.fuente
                                            font.pixelSize: Ui.s(7)
                                            font.letterSpacing: Ui.f(0.5)
                                        }
                                    }

                                    // Insignia de fondo actual
                                    Rectangle {
                                        visible: tarjetaFondo.actual
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        anchors.margins: Ui.s(4)

                                        width: textoActual.implicitWidth + Ui.s(8)
                                        height: Ui.s(14)
                                        radius: Ui.s(1)
                                        color: "#CC171717"
                                        border.width: Math.max(1, Ui.s(1))
                                        border.color: selector.colAccent

                                        Text {
                                            id: textoActual

                                            anchors.centerIn: parent
                                            text: "ACTUAL"
                                            color: selector.colAccent
                                            font.family: Ui.fuente
                                            font.pixelSize: Ui.s(7)
                                            font.letterSpacing: Ui.f(0.5)
                                        }
                                    }
                                }

                                Text {
                                    width: parent.width
                                    text: tarjetaFondo.modelData.name
                                    color: tarjetaFondo.seleccionado
                                        || tarjetaFondo.actual
                                        ? selector.colText
                                        : selector.colMuted
                                    font.family: Ui.fuente
                                    font.pixelSize: Ui.s(9)
                                    font.letterSpacing: Ui.f(0.3)
                                    elide: Text.ElideMiddle
                                    maximumLineCount: 1
                                    wrapMode: Text.NoWrap
                                    horizontalAlignment: Text.AlignLeft
                                }
                            }

                            // Marca superior de selección
                            Rectangle {
                                visible: tarjetaFondo.seleccionado
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: Ui.s(4)
                                anchors.rightMargin: Ui.s(4)
                                height: Math.max(2, Ui.s(2))
                                color: selector.colAccent
                            }

                            MouseArea {
                                id: fondoPointer

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (selector.aplicando)
                                        return
                                    selector.seleccionado = tarjetaFondo.index
                                    selector.aplicar(tarjetaFondo.modelData)
                                }
                            }
                        }
                    }

                    // Estado vacío / carga
                    Text {
                        anchors.centerIn: parent
                        visible: selector.filtrados.length === 0 && !selector.cargando
                        text: selector.fondos.length === 0
                            ? "SIN FONDOS EN LA CARPETA"
                            : "SIN RESULTADOS"
                        color: selector.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(0.8)
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: selector.cargando && selector.fondos.length === 0
                        text: "CARGANDO FONDOS…"
                        color: selector.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(0.8)
                    }

                    // Velo mientras se aplica el fondo
                    Rectangle {
                        anchors.fill: parent
                        visible: selector.aplicando
                        color: "#CC1C1C1A"

                        MouseArea {
                            anchors.fill: parent
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "APLICANDO FONDO…"
                            color: selector.colAccent
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(10)
                            font.letterSpacing: Ui.f(1.0)
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Ui.s(1))
                    color: selector.colLine
                    opacity: 0.45
                }

                // Pie
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(8)

                    Text {
                        Layout.fillWidth: true
                        text: selector.error.length > 0
                            ? selector.error
                            : (selector.aplicando
                                ? "APLICANDO FONDO…"
                                : "↑↓←→ NAVEGAR · ENTER APLICAR · F5 RECARGAR · ESC CERRAR")
                        color: selector.error.length > 0
                            ? selector.colWarning
                            : (selector.aplicando
                                ? selector.colAccent
                                : selector.colDim)
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(8)
                        font.letterSpacing: Ui.f(0.5)
                        elide: Text.ElideRight
                    }

                    Text {
                        text: selector.filtrados.length + " FONDOS"
                        color: selector.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(8)
                        font.letterSpacing: Ui.f(0.6)
                    }
                }
            }
        }
    }
}
