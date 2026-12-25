pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "../components"

// Panel de ajustes rápidos estilo YoRHa.
// Se abre al hacer clic en los indicadores de audio, red o batería.
PanelWindow {
    id: panel

    property bool open: false
    property bool cerrando: false
    // Sección visible: "todo", "audio", "red" o "sistema"
    property string seccion: "todo"

    readonly property bool verAudio: seccion === "todo" || seccion === "audio"
    readonly property bool verBrillo: seccion === "todo" || seccion === "sistema"
    readonly property bool verRed: seccion === "todo" || seccion === "red"
    readonly property bool verBluetooth: seccion === "todo" || seccion === "red"
    readonly property bool verSistema: seccion === "todo" || seccion === "sistema"

    signal closeRequested()
    signal openPowerMenu()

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

    // ------------------------------------------------------------------
    // Audio (PipeWire)
    // ------------------------------------------------------------------
    // Estado de audio compartido (único PwObjectTracker en AudioMonitor).
    property var monitorAudio: null
    readonly property var salida: monitorAudio ? monitorAudio.salida : null
    readonly property var fuente: monitorAudio ? monitorAudio.fuente : null
    property bool mostrarSalidas: false
    readonly property var salidas: monitorAudio ? monitorAudio.salidas : []

    // ------------------------------------------------------------------
    // Brillo (backlight del kernel + brightness-step)
    // ------------------------------------------------------------------
    property real brillo: 0
    property bool brilloDisponible: false
    property bool ajustandoBrillo: false

    function actualizarBrillo(texto) {
        var lineas = String(texto || "").trim().split(/\s+/)
        if (lineas.length < 2)
            return
        var actual = Number(lineas[0])
        var maximo = Number(lineas[1])
        if (!isFinite(actual) || !isFinite(maximo) || maximo <= 0)
            return
        panel.brilloDisponible = true
        if (!panel.ajustandoBrillo)
            panel.brillo = Math.max(0, Math.min(1, actual / maximo))
    }

    Timer {
        id: leerBrilloTimer

        interval: 1500
        repeat: true
        running: panel.open
        triggeredOnStart: true

        onTriggered: {
            if (!leerBrilloProceso.running)
                leerBrilloProceso.running = true
        }
    }

    Process {
        id: leerBrilloProceso

        command: [
            "sh", "-c",
            "$HOME/.config/quickshell/scripts/brightness-step get"
        ]

        stdout: StdioCollector {
            onStreamFinished: panel.actualizarBrillo(text)
        }
    }

    Timer {
        id: esperarBrilloTimer
        interval: 600
        onTriggered: panel.ajustandoBrillo = false
    }

    Timer {
        id: escribirBrilloTimer
        interval: 60
        onTriggered: {
            var pct = Math.round(panel.brillo * 100)
            escribirBrilloProceso.command = [
                "sh", "-c",
                "$HOME/.config/quickshell/scripts/brightness-step set " + pct
            ]
            escribirBrilloProceso.running = true
        }
    }

    Process {
        id: escribirBrilloProceso
    }

    function moverBrillo(v) {
        var nuevo = Math.max(0, Math.min(1, v))
        panel.brillo = nuevo
        panel.ajustandoBrillo = true
        esperarBrilloTimer.restart()
        escribirBrilloTimer.restart()
    }

    // ------------------------------------------------------------------
    // Red (NetworkManager vía Quickshell.Networking)
    // ------------------------------------------------------------------
    property var wifiDispositivo: Networking.devices.values.find(
        function(d) { return d.type === DeviceType.Wifi }
    ) ?? null
    property bool wifiActivo: Networking.wifiEnabled
    property var redes: []
    property var redSeleccionada: null
    property var redIntentando: null
    property string claveRed: ""
    property string mensajeRed: ""
    property string errorRed: ""

    readonly property var ethernetDispositivo: Networking.devices.values.find(
        function(d) { return d.type === DeviceType.Wired && d.connected }
    ) ?? null

    readonly property string resumenRed: {
        if (ethernetDispositivo)
            return "ETHERNET · " + (ethernetDispositivo.name || "conectado")
                + (ethernetDispositivo.address ? " · " + ethernetDispositivo.address : "")
        var activa = redes.find(function(r) { return r.connected })
        if (activa)
            return "WIFI · " + activa.name
                + (wifiDispositivo && wifiDispositivo.address
                    ? " · " + wifiDispositivo.address : "")
        return wifiActivo ? "SIN CONEXIÓN" : "WIFI DESACTIVADO"
    }

    function actualizarRedes() {
        var d = panel.wifiDispositivo
        var lista = d && d.networks ? (d.networks.values ?? []) : []
        var copia = lista.slice()
        copia.sort(function(a, b) {
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1
            return (b.signalStrength || 0) - (a.signalStrength || 0)
        })
        panel.redes = copia

        if (panel.redIntentando && panel.redIntentando.connected) {
            panel.mensajeRed = ""
            panel.redIntentando = null
            esperaRedTimer.stop()
        }
    }

    function actualizarEscaneo() {
        if (!panel.wifiDispositivo)
            return
        panel.wifiDispositivo.scannerEnabled = panel.open && panel.wifiActivo
    }

    function redSegura(net) {
        if (!net)
            return false
        return net.security !== WifiSecurityType.Open
            && net.security !== WifiSecurityType.Owe
    }

    function intentarConectar(net, psk) {
        if (!net)
            return
        panel.errorRed = ""
        panel.mensajeRed = "CONECTANDO A " + net.name + "…"
        panel.redIntentando = net
        if (psk !== undefined && psk !== null && String(psk).length > 0)
            net.connectWithPsk(String(psk))
        else
            net.connect()
        esperaRedTimer.restart()
    }

    function elegirRed(net) {
        if (!net)
            return
        panel.errorRed = ""
        if (net.connected) {
            net.disconnect()
            panel.mensajeRed = ""
            panel.redIntentando = null
            esperaRedTimer.stop()
            return
        }
        if (net.known || !redSegura(net)) {
            panel.redSeleccionada = null
            panel.claveRed = ""
            intentarConectar(net)
            return
        }
        panel.redSeleccionada = net
        panel.claveRed = ""
        panel.mensajeRed = ""
        Qt.callLater(function() {
            campoClave.forceActiveFocus()
        })
    }

    function confirmarClave() {
        var net = panel.redSeleccionada
        if (!net)
            return
        var psk = panel.claveRed
        panel.redSeleccionada = null
        panel.claveRed = ""
        intentarConectar(net, psk)
    }

    function cancelarClave() {
        panel.redSeleccionada = null
        panel.claveRed = ""
    }

    onOpenChanged: {
        if (open) {
            cerrarTimer.stop()
            cerrando = false
            mostrarSalidas = false
            errorRed = ""
            mensajeRed = ""
            redSeleccionada = null
            claveRed = ""
            actualizarRedes()
            actualizarBt()
            actualizarEscaneo()
        } else if (!cerrando) {
            cerrando = true
            cerrarTimer.restart()
            redSeleccionada = null
            claveRed = ""
            actualizarEscaneo()
        }
    }

    onWifiActivoChanged: actualizarEscaneo()

    Timer {
        id: refrescoRed

        interval: 1500
        repeat: true
        running: panel.open

        onTriggered: {
            panel.actualizarRedes()
            panel.actualizarBt()
        }
    }

    Timer {
        id: esperaRedTimer

        interval: 12000
        onTriggered: {
            if (panel.redIntentando && !panel.redIntentando.connected) {
                panel.errorRed = "NO SE PUDO CONECTAR A " + panel.redIntentando.name
                panel.mensajeRed = ""
                panel.redIntentando = null
            }
        }
    }

    // ------------------------------------------------------------------
    // Bluetooth
    // ------------------------------------------------------------------
    property var btAdaptador: Bluetooth.defaultAdapter
    property var btDispositivos: []

    function actualizarBt() {
        var a = panel.btAdaptador
        if (!a || !a.devices) {
            panel.btDispositivos = []
            return
        }
        var lista = (a.devices.values ?? []).filter(function(d) { return d.paired })
        var copia = lista.slice()
        copia.sort(function(a, b) {
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1
            return String(a.name || "").localeCompare(String(b.name || ""))
        })
        panel.btDispositivos = copia
    }

    onBtAdaptadorChanged: actualizarBt()

    // ------------------------------------------------------------------
    // Energía (UPower + power-profiles-daemon)
    // ------------------------------------------------------------------
    property var bateria: UPower.devices.values.find(
        function(d) { return d.isLaptopBattery && d.ready }
    ) ?? null
    property string perfilEnergia: ""
    property bool perfilDisponible: false

    readonly property bool bateriaCargando: bateria
        ? (bateria.state === UPowerDeviceState.Charging
            || bateria.state === UPowerDeviceState.FullyCharged
            || bateria.state === UPowerDeviceState.PendingCharge)
        : false

    readonly property string estadoBateria: {
        if (!bateria)
            return "SIN BATERÍA"
        switch (bateria.state) {
            case UPowerDeviceState.Charging:
                return "CARGANDO"
            case UPowerDeviceState.Discharging:
                return "DESCARGANDO"
            case UPowerDeviceState.FullyCharged:
                return "CARGA COMPLETA"
            case UPowerDeviceState.PendingCharge:
                return "CARGANDO"
            case UPowerDeviceState.PendingDischarge:
                return "DESCARGANDO"
            case UPowerDeviceState.Empty:
                return "VACÍA"
            default:
                return ""
        }
    }

    readonly property var perfiles: [
        { id: "performance", etiqueta: "REND" },
        { id: "balanced", etiqueta: "EQUIL" },
        { id: "power-saver", etiqueta: "AHORRO" }
    ]

    function fijarPerfil(id) {
        panel.perfilEnergia = id
        perfilEscritura.command = ["powerprofilesctl", "set", id]
        perfilEscritura.running = true
    }

    Timer {
        id: leerPerfilTimer

        interval: 5000
        repeat: true
        running: panel.open
        triggeredOnStart: true

        onTriggered: {
            if (!perfilLectura.running)
                perfilLectura.running = true
        }
    }

    Process {
        id: perfilLectura

        command: ["powerprofilesctl", "get"]

        stdout: StdioCollector {
            onStreamFinished: {
                var t = String(text || "").trim()
                if (t.length > 0) {
                    panel.perfilDisponible = true
                    panel.perfilEnergia = t
                } else {
                    panel.perfilDisponible = false
                }
            }
        }
    }

    Process {
        id: perfilEscritura

        onExited: {
            panel.perfilDisponible = panel.perfilEnergia.length > 0
        }
    }

    Process {
        id: bloquearProceso
        command: [Quickshell.shellPath("scripts/lock-session")]
    }

    // ------------------------------------------------------------------
    // Ventana
    // ------------------------------------------------------------------
    readonly property real anchoPanel: Math.min(Ui.s(360), width - Ui.s(24))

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
    WlrLayershell.namespace: "quickshell-quick-settings"
    WlrLayershell.keyboardFocus: open
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    Timer {
        id: cerrarTimer

        interval: 210
        repeat: false

        onTriggered: panel.cerrando = false
    }

    Item {
        id: backdrop

        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: panel.closeRequested()

        MouseArea {
            anchors.fill: parent
            onClicked: panel.closeRequested()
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

            width: panel.anchoPanel
            height: Math.min(
                contenido.implicitHeight + Ui.s(32),
                backdrop.height - Ui.s(58)
            )

            color: Theme.colBar
            radius: Ui.s(2)

            opacity: panel.open ? 1 : 0
            scale: panel.open ? 1 : 0.97
            transformOrigin: Item.TopRight

            transform: Translate {
                y: panel.open ? 0 : -(card.height + Ui.s(12))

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
                color: panel.colLine
            }

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(1, Ui.s(1))
                color: panel.colLine
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Math.max(1, Ui.s(1))
                color: panel.colLine
            }

            Flickable {
                id: scroll

                anchors.fill: parent
                anchors.margins: Ui.s(16)

                contentWidth: width
                contentHeight: contenido.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height

                ColumnLayout {
                    id: contenido

                    width: scroll.width
                    spacing: Ui.s(8)

                    // Cabecera
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Ui.s(8)

                        Rectangle {
                            Layout.preferredWidth: Ui.s(3)
                            Layout.preferredHeight: Ui.s(14)
                            color: panel.colAccent
                        }

                        Text {
                            Layout.fillWidth: true
                            text: panel.seccion === "audio"
                                ? "AUDIO // MULTIMEDIA"
                                : panel.seccion === "red"
                                    ? "RED // CONECTIVIDAD"
                                    : panel.seccion === "sistema"
                                        ? "SISTEMA // ENERGÍA"
                                        : "AJUSTES RÁPIDOS // SISTEMA"
                            color: panel.colText
                            elide: Text.ElideRight
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(11)
                            font.letterSpacing: Ui.f(1.0)
                        }

                        Text {
                            text: "YORHA // ESC"
                            color: panel.colDim
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(9)
                            font.letterSpacing: Ui.f(1.0)
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.max(1, Ui.s(1))
                        color: panel.colLine
                        opacity: 0.6
                    }

                    // --------------------------------------------------
                    // 01 // AUDIO
                    // --------------------------------------------------
                    RowLayout {
                        visible: panel.verAudio
                        Layout.fillWidth: true
                        spacing: Ui.s(6)

                        Text {
                            text: "01 // AUDIO"
                            color: panel.colAccent
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(1.0)
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(1, Ui.s(1))
                            color: panel.colSoftLine
                        }
                    }

                    QuickSlider {
                        visible: panel.verAudio
                        Layout.fillWidth: true
                        etiqueta: "VOLUMEN"
                        mostrarSilencio: true
                        valor: panel.salida && panel.salida.ready && panel.salida.audio
                            ? panel.salida.audio.volume
                            : 0
                        silenciado: panel.salida && panel.salida.ready && panel.salida.audio
                            ? panel.salida.audio.muted
                            : false

                        onMovido: function(v) {
                            if (panel.salida && panel.salida.ready && panel.salida.audio)
                                panel.salida.audio.volume = v
                        }

                        onSilencioAlternado: {
                            if (panel.salida && panel.salida.ready && panel.salida.audio)
                                panel.salida.audio.muted = !panel.salida.audio.muted
                        }
                    }

                    QuickSlider {
                        visible: panel.verAudio
                        Layout.fillWidth: true
                        etiqueta: "MICRÓFONO"
                        mostrarSilencio: true
                        valor: panel.fuente && panel.fuente.ready && panel.fuente.audio
                            ? panel.fuente.audio.volume
                            : 0
                        silenciado: panel.fuente && panel.fuente.ready && panel.fuente.audio
                            ? panel.fuente.audio.muted
                            : false

                        onMovido: function(v) {
                            if (panel.fuente && panel.fuente.ready && panel.fuente.audio)
                                panel.fuente.audio.volume = v
                        }

                        onSilencioAlternado: {
                            if (panel.fuente && panel.fuente.ready && panel.fuente.audio)
                                panel.fuente.audio.muted = !panel.fuente.audio.muted
                        }
                    }

                    // Selector de dispositivo de salida
                    Rectangle {
                        visible: panel.verAudio
                        Layout.fillWidth: true
                        Layout.preferredHeight: Ui.s(24)
                        radius: Ui.s(1)
                        color: selectorPointer.containsMouse ? panel.colHover : "transparent"
                        border.width: Math.max(1, Ui.s(1))
                        border.color: panel.colSoftLine

                        Behavior on color {
                            ColorAnimation { duration: 110 }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Ui.s(8)
                            anchors.rightMargin: Ui.s(8)
                            spacing: Ui.s(6)

                            Text {
                                text: "SALIDA"
                                color: panel.colDim
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(8)
                                font.letterSpacing: Ui.f(0.8)
                            }

                            Text {
                                Layout.fillWidth: true
                                text: panel.mostrarSalidas
                                    ? "SELECCIONAR DISPOSITIVO"
                                    : (panel.salida && panel.salida.ready
                                        ? (panel.salida.description || panel.salida.name || "SIN NOMBRE")
                                        : "SIN SALIDA")
                                color: panel.colMuted
                                elide: Text.ElideRight
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(8)
                                font.letterSpacing: Ui.f(0.8)
                            }

                            Text {
                                text: panel.mostrarSalidas ? "▴" : "▾"
                                color: panel.colAccent
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(10)
                            }
                        }

                        MouseArea {
                            id: selectorPointer

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.mostrarSalidas = !panel.mostrarSalidas
                        }
                    }

                    Rectangle {
                        visible: panel.verAudio && panel.mostrarSalidas && panel.salidas.length > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible
                            ? salidasLista.implicitHeight + Ui.s(8)
                            : 0
                        color: panel.colPanel
                        radius: Ui.s(1)
                        border.width: Math.max(1, Ui.s(1))
                        border.color: panel.colSoftLine

                        ColumnLayout {
                            id: salidasLista

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: Ui.s(4)
                            spacing: Ui.s(1)

                            Repeater {
                                model: panel.salidas

                                delegate: Rectangle {
                                    required property var modelData

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Ui.s(24)
                                    radius: Ui.s(1)
                                    color: {
                                        if (panel.salida === modelData)
                                            return Theme.colHoverDeep
                                        return salidaPointer.containsMouse
                                            ? panel.colHover : "transparent"
                                    }

                                    Text {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.leftMargin: Ui.s(6)
                                        anchors.rightMargin: Ui.s(6)
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: (panel.salida === modelData ? "· " : "  ")
                                            + (modelData.description || modelData.name || "SIN NOMBRE")
                                        color: panel.salida === modelData
                                            ? panel.colText : panel.colMuted
                                        elide: Text.ElideRight
                                        font.family: Ui.fuente
                                        font.pixelSize: Ui.s(9)
                                        font.letterSpacing: Ui.f(0.6)
                                    }

                                    MouseArea {
                                        id: salidaPointer

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Pipewire.preferredDefaultAudioSink = modelData
                                            panel.mostrarSalidas = false
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // --------------------------------------------------
                    // 03 // RED
                    // --------------------------------------------------
                    RowLayout {
                        visible: panel.verRed
                        Layout.fillWidth: true
                        spacing: Ui.s(6)

                        Text {
                            text: "02 // RED"
                            color: panel.colAccent
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(1.0)
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(1, Ui.s(1))
                            color: panel.colSoftLine
                        }

                        Text {
                            text: panel.resumenRed
                            color: panel.colDim
                            elide: Text.ElideRight
                            Layout.maximumWidth: Ui.s(190)
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.6)
                        }
                    }

                    QuickToggle {
                        visible: panel.verRed
                        Layout.fillWidth: true
                        etiqueta: "WIFI"
                        detalle: panel.wifiActivo
                            ? (panel.redes.length > 0
                                ? panel.redes.length + " REDES DETECTADAS"
                                : "BUSCANDO REDES…")
                            : "DESACTIVADO"
                        activo: panel.wifiActivo

                        onAlternado: function(nuevo) {
                            Networking.wifiEnabled = nuevo
                        }
                    }

                    // Lista de redes
                    Flickable {
                        visible: panel.verRed && panel.wifiActivo && panel.redes.length > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible
                            ? Math.min(redesLista.implicitHeight, Ui.s(168))
                            : 0
                        contentWidth: width
                        contentHeight: redesLista.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: redesLista

                            width: parent.width
                            spacing: Ui.s(1)

                            Repeater {
                                model: panel.redes

                                delegate: Rectangle {
                                    id: filaRed

                                    required property var modelData

                                    readonly property bool esConectada: modelData.connected
                                    readonly property bool esSeleccionada: panel.redSeleccionada === modelData
                                    readonly property bool esSegura: panel.redSegura(modelData)
                                    readonly property bool conectando: modelData.state === ConnectionState.Connecting

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Ui.s(26)
                                    radius: Ui.s(1)
                                    color: esSeleccionada
                                        ? Theme.colHoverDeep
                                        : (redPointer.containsMouse ? panel.colHover : "transparent")

                                    Behavior on color {
                                        ColorAnimation { duration: 110 }
                                    }

                                    Rectangle {
                                        visible: filaRed.esConectada
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: Ui.s(2)
                                        color: panel.colAccent
                                    }

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: Ui.s(8)
                                        anchors.right: estadoRed.left
                                        anchors.rightMargin: Ui.s(8)
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.name || "RED OCULTA"
                                        color: filaRed.esConectada ? panel.colText : panel.colMuted
                                        elide: Text.ElideRight
                                        font.family: Ui.fuente
                                        font.pixelSize: Ui.s(9)
                                        font.letterSpacing: Ui.f(0.6)
                                    }

                                    Text {
                                        id: estadoRed

                                        anchors.right: parent.right
                                        anchors.rightMargin: Ui.s(8)
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: filaRed.conectando
                                            ? "CONECTANDO…"
                                            : (filaRed.esConectada
                                                ? "CONECTADA"
                                                : Math.round((modelData.signalStrength || 0) * 100)
                                                    + "%" + (filaRed.esSegura ? " · SEC" : ""))
                                        color: filaRed.esConectada || filaRed.conectando
                                            ? panel.colAccent : panel.colDim
                                        font.family: Ui.fuente
                                        font.pixelSize: Ui.s(8)
                                        font.letterSpacing: Ui.f(0.6)
                                    }

                                    MouseArea {
                                        id: redPointer

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: panel.elegirRed(modelData)
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: panel.verRed && panel.wifiActivo && panel.redes.length === 0
                        Layout.fillWidth: true
                        text: "BUSCANDO REDES…"
                        color: panel.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(8)
                        font.letterSpacing: Ui.f(0.8)
                    }

                    // Campo de contraseña inline
                    Rectangle {
                        visible: panel.verRed && panel.redSeleccionada !== null
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? Ui.s(30) : 0
                        radius: Ui.s(1)
                        color: panel.colPanel
                        border.width: Math.max(1, Ui.s(1))
                        border.color: campoClave.activeFocus ? panel.colAccent : panel.colLine

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Ui.s(8)
                            anchors.rightMargin: Ui.s(4)
                            spacing: Ui.s(6)

                            Text {
                                text: "CLAVE"
                                color: panel.colDim
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(8)
                                font.letterSpacing: Ui.f(0.8)
                            }

                            TextInput {
                                id: campoClave

                                Layout.fillWidth: true
                                Layout.preferredHeight: Ui.s(20)
                                verticalAlignment: TextInput.AlignVCenter
                                text: panel.claveRed
                                echoMode: TextInput.Password
                                passwordCharacter: "•"
                                color: panel.colText
                                selectionColor: panel.colAccent
                                selectedTextColor: Theme.colBackground
                                clip: true
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(9)
                                font.letterSpacing: Ui.f(0.8)

                                onTextEdited: panel.claveRed = text
                                onAccepted: panel.confirmarClave()
                                Keys.onEscapePressed: function(event) {
                                    panel.cancelarClave()
                                    event.accepted = true
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: textoConectar.implicitWidth + Ui.s(12)
                                Layout.preferredHeight: Ui.s(20)
                                radius: Ui.s(1)
                                color: conectarPointer.containsMouse ? Theme.colHoverDeep : "transparent"
                                border.width: Math.max(1, Ui.s(1))
                                border.color: conectarPointer.containsMouse
                                    ? panel.colAccent : panel.colSoftLine

                                Text {
                                    id: textoConectar

                                    anchors.centerIn: parent
                                    text: "CONECTAR"
                                    color: panel.colText
                                    font.family: Ui.fuente
                                    font.pixelSize: Ui.s(8)
                                    font.letterSpacing: Ui.f(0.8)
                                }

                                MouseArea {
                                    id: conectarPointer

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: panel.confirmarClave()
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: Ui.s(20)
                                Layout.preferredHeight: Ui.s(20)
                                radius: Ui.s(1)
                                color: cancelarPointer.containsMouse ? panel.colHover : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "×"
                                    color: panel.colMuted
                                    font.family: Ui.fuente
                                    font.pixelSize: Ui.s(12)
                                }

                                MouseArea {
                                    id: cancelarPointer

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: panel.cancelarClave()
                                }
                            }
                        }
                    }

                    Text {
                        visible: panel.verRed && panel.mensajeRed.length > 0
                        Layout.fillWidth: true
                        text: panel.mensajeRed
                        color: panel.colMuted
                        elide: Text.ElideRight
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(8)
                        font.letterSpacing: Ui.f(0.8)
                    }

                    Text {
                        visible: panel.verRed && panel.errorRed.length > 0
                        Layout.fillWidth: true
                        text: panel.errorRed
                        color: panel.colWarning
                        elide: Text.ElideRight
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(8)
                        font.letterSpacing: Ui.f(0.8)
                    }

                    // --------------------------------------------------
                    // 04 // BLUETOOTH
                    // --------------------------------------------------
                    RowLayout {
                        visible: panel.verBluetooth && panel.btAdaptador !== null
                        Layout.fillWidth: true
                        spacing: Ui.s(6)

                        Text {
                            text: "03 // BLUETOOTH"
                            color: panel.colAccent
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(1.0)
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(1, Ui.s(1))
                            color: panel.colSoftLine
                        }
                    }

                    QuickToggle {
                        visible: panel.verBluetooth && panel.btAdaptador !== null
                        Layout.fillWidth: true
                        etiqueta: "ADAPTADOR"
                        detalle: panel.btAdaptador && panel.btAdaptador.enabled
                            ? (panel.btDispositivos.length > 0
                                ? panel.btDispositivos.length + " DISPOSITIVOS EMPAREJADOS"
                                : "SIN DISPOSITIVOS")
                            : "DESACTIVADO"
                        activo: panel.btAdaptador ? panel.btAdaptador.enabled : false

                        onAlternado: function(nuevo) {
                            if (panel.btAdaptador)
                                panel.btAdaptador.enabled = nuevo
                        }
                    }

                    ColumnLayout {
                        visible: panel.verBluetooth
                            && panel.btAdaptador !== null
                            && panel.btAdaptador.enabled
                            && panel.btDispositivos.length > 0
                        Layout.fillWidth: true
                        spacing: Ui.s(1)

                        Repeater {
                            model: panel.btDispositivos

                            delegate: Rectangle {
                                required property var modelData

                                Layout.fillWidth: true
                                Layout.preferredHeight: Ui.s(26)
                                radius: Ui.s(1)
                                color: btPointer.containsMouse ? panel.colHover : "transparent"

                                Behavior on color {
                                    ColorAnimation { duration: 110 }
                                }

                                Rectangle {
                                    visible: modelData.connected
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: Ui.s(2)
                                    color: panel.colAccent
                                }

                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: Ui.s(8)
                                    anchors.right: estadoBt.left
                                    anchors.rightMargin: Ui.s(8)
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.name || "DISPOSITIVO"
                                    color: modelData.connected ? panel.colText : panel.colMuted
                                    elide: Text.ElideRight
                                    font.family: Ui.fuente
                                    font.pixelSize: Ui.s(9)
                                    font.letterSpacing: Ui.f(0.6)
                                }

                                Text {
                                    id: estadoBt

                                    anchors.right: parent.right
                                    anchors.rightMargin: Ui.s(8)
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: {
                                        var extra = ""
                                        if (modelData.batteryAvailable && modelData.battery > 0) {
                                            let pct = modelData.battery <= 1
                                                ? Math.round(modelData.battery * 100)
                                                : Math.round(modelData.battery)
                                            extra = " · " + pct + "%"
                                        }
                                        return (modelData.connected ? "CONECTADO" : "CONECTAR") + extra
                                    }
                                    color: modelData.connected ? panel.colAccent : panel.colDim
                                    font.family: Ui.fuente
                                    font.pixelSize: Ui.s(8)
                                    font.letterSpacing: Ui.f(0.6)
                                }

                                MouseArea {
                                    id: btPointer

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.connected)
                                            modelData.disconnect()
                                        else
                                            modelData.connect()
                                    }
                                }
                            }
                        }
                    }

                    // --------------------------------------------------
                    // 05 // SISTEMA
                    // --------------------------------------------------
                    RowLayout {
                        visible: panel.verSistema
                        Layout.fillWidth: true
                        spacing: Ui.s(6)

                        Text {
                            text: "04 // SISTEMA"
                            color: panel.colAccent
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(1.0)
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(1, Ui.s(1))
                            color: panel.colSoftLine
                        }
                    }

                    // Tarjeta de batería destacada (oculta en equipos sin batería)
                    Rectangle {
                        visible: panel.verSistema && panel.bateria !== null
                        Layout.fillWidth: true
                        Layout.preferredHeight: visible ? Ui.s(78) : 0
                        color: panel.colPanel
                        radius: Ui.s(1)
                        border.width: Math.max(1, Ui.s(1))
                        border.color: panel.bateria
                            && panel.bateria.percentage <= 0.2
                            && !panel.bateriaCargando
                            ? panel.colWarning
                            : panel.colSoftLine

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Ui.s(10)
                            anchors.rightMargin: Ui.s(10)
                            anchors.topMargin: Ui.s(8)
                            anchors.bottomMargin: Ui.s(8)
                            spacing: Ui.s(6)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Ui.s(8)

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Ui.s(2)

                                    Text {
                                        text: "BATERÍA"
                                        color: panel.colDim
                                        font.family: Ui.fuente
                                        font.pixelSize: Ui.s(8)
                                        font.letterSpacing: Ui.f(1.0)
                                    }

                                    Text {
                                        text: panel.bateria
                                            ? (panel.estadoBateria.length > 0
                                                ? panel.estadoBateria
                                                : "EN BATERÍA")
                                            : "SIN BATERÍA"
                                        color: panel.bateriaCargando
                                            ? panel.colAccent
                                            : (panel.bateria
                                                && panel.bateria.percentage <= 0.2
                                                ? panel.colWarning
                                                : panel.colMuted)
                                        font.family: Ui.fuente
                                        font.pixelSize: Ui.s(10)
                                        font.letterSpacing: Ui.f(0.8)
                                    }
                                }

                                Text {
                                    Layout.alignment: Qt.AlignBottom
                                    text: panel.bateria
                                        ? Math.round(panel.bateria.percentage * 100)
                                        : "--"
                                    color: panel.bateria
                                        && panel.bateria.percentage <= 0.2
                                        && !panel.bateriaCargando
                                        ? panel.colWarning
                                        : panel.colText
                                    font.family: Ui.fuente
                                    font.pixelSize: Ui.s(26)
                                    font.letterSpacing: Ui.f(1.0)
                                }

                                Text {
                                    Layout.alignment: Qt.AlignBottom
                                    Layout.bottomMargin: Ui.s(4)
                                    text: "%"
                                    color: panel.colAccent
                                    font.family: Ui.fuente
                                    font.pixelSize: Ui.s(11)
                                }
                            }

                            // Barra de carga
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Ui.s(5)
                                color: Theme.colSoftLine

                                Rectangle {
                                    width: parent.width * (panel.bateria
                                        ? Math.max(0, Math.min(1, panel.bateria.percentage))
                                        : 0)
                                    height: parent.height
                                    color: panel.bateriaCargando
                                        ? Theme.colText
                                        : (panel.bateria && panel.bateria.percentage <= 0.2
                                            ? panel.colWarning
                                            : panel.colAccent)

                                    Behavior on width {
                                        NumberAnimation { duration: 180 }
                                    }
                                }
                            }
                        }
                    }

                    // Brillo (dentro de la sección Sistema)
                    QuickSlider {
                        visible: panel.verSistema && panel.brilloDisponible
                        Layout.fillWidth: true
                        etiqueta: "BRILLO · PANTALLA"
                        valor: panel.brillo

                        onMovido: function(v) {
                            panel.moverBrillo(v)
                        }
                    }

                    // Perfil de energía
                    RowLayout {
                        visible: panel.verSistema && panel.perfilDisponible
                        Layout.fillWidth: true
                        spacing: Ui.s(8)

                        Text {
                            Layout.fillWidth: true
                            text: "PERFIL DE ENERGÍA"
                            color: panel.colDim
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.8)
                        }

                        Row {
                            visible: panel.perfilDisponible
                            spacing: Ui.s(3)

                            Repeater {
                                model: panel.perfiles

                                delegate: Rectangle {
                                    required property var modelData

                                    readonly property bool activo: panel.perfilEnergia === modelData.id

                                    width: textoPerfil.implicitWidth + Ui.s(10)
                                    height: Ui.s(18)
                                    radius: Ui.s(1)
                                    color: activo
                                        ? Theme.colHoverDeep
                                        : (perfilPointer.containsMouse ? panel.colHover : "transparent")
                                    border.width: Math.max(1, Ui.s(1))
                                    border.color: activo ? panel.colAccent : panel.colSoftLine

                                    Text {
                                        id: textoPerfil

                                        anchors.centerIn: parent
                                        text: modelData.etiqueta
                                        color: activo ? panel.colText : panel.colDim
                                        font.family: Ui.fuente
                                        font.pixelSize: Ui.s(8)
                                        font.letterSpacing: Ui.f(0.5)
                                    }

                                    MouseArea {
                                        id: perfilPointer

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: panel.fijarPerfil(modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    // Acciones de sesión
                    RowLayout {
                        visible: panel.verSistema
                        Layout.fillWidth: true
                        spacing: Ui.s(6)

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Ui.s(26)
                            radius: Ui.s(1)
                            color: lockPointer.containsMouse ? panel.colHover : "transparent"
                            border.width: Math.max(1, Ui.s(1))
                            border.color: lockPointer.containsMouse
                                ? panel.colAccent : panel.colSoftLine

                            Behavior on color {
                                ColorAnimation { duration: 110 }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "BLOQUEAR"
                                color: panel.colMuted
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(9)
                                font.letterSpacing: Ui.f(0.8)
                            }

                            MouseArea {
                                id: lockPointer

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    panel.closeRequested()
                                    bloquearProceso.running = true
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Ui.s(26)
                            radius: Ui.s(1)
                            color: powerPointer.containsMouse ? panel.colHover : "transparent"
                            border.width: Math.max(1, Ui.s(1))
                            border.color: powerPointer.containsMouse
                                ? panel.colWarning : panel.colSoftLine

                            Behavior on color {
                                ColorAnimation { duration: 110 }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "ENERGÍA"
                                color: panel.colText
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(9)
                                font.letterSpacing: Ui.f(0.8)
                            }

                            MouseArea {
                                id: powerPointer

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panel.openPowerMenu()
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "CLIC EN UN INDICADOR · SUPER + A // PANEL COMPLETO"
                        color: panel.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(8)
                        font.letterSpacing: Ui.f(0.8)
                    }
                }
            }

            // Barra de desplazamiento sutil
            Rectangle {
                visible: scroll.contentHeight > scroll.height
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.topMargin: Ui.s(10)
                anchors.bottomMargin: Ui.s(10)
                width: Ui.s(2)
                color: panel.colSoftLine
                opacity: 0.8

                Rectangle {
                    width: parent.width
                    height: Math.max(
                        Ui.s(20),
                        parent.height * (scroll.height / Math.max(1, scroll.contentHeight))
                    )
                    y: {
                        var recorrido = Math.max(1, scroll.contentHeight - scroll.height)
                        return (parent.height - height) * (scroll.contentY / recorrido)
                    }
                    color: panel.colAccent
                    opacity: 0.8
                }
            }
        }
        }
    }
}
