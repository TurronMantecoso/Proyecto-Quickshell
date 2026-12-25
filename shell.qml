//@ pragma UseQApplication

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io

import "./components"
import "./modules"

ShellRoot {
    id: shellRoot

    // Carga directa de la fuente empaquetada para no depender de la caché del sistema
    FontLoader {
        id: departureMonoFont
        source: Qt.resolvedUrl("assets/fonts/DepartureMono-Regular.otf")
    }

    // Estado global del lanzador. Es un overlay a pantalla completa y no
    // exclusivo: puede convivir con los paneles y cerrarse sin afectarlos.
    property bool launcherOpen: false

    // Panel activo. Los paneles son exclusivos entre sí; "" = ninguno.
    // Valores: "quicksettings", "dashboard", "calendar", "notifications",
    // "power", "clipboard", "wallpaper", "media" o "tray".
    property string overlayActivo: ""

    // Sección visible del panel de ajustes rápidos:
    // "todo", "audio", "red" o "sistema".
    property string quickSettingsSeccion: "todo"

    // Alias de solo lectura para que la barra y los overlays consulten el
    // estado con los nombres de siempre.
    readonly property bool dashboardOpen: overlayActivo === "dashboard"
    readonly property bool calendarOpen: overlayActivo === "calendar"
    readonly property bool notificationsOpen: overlayActivo === "notifications"
    readonly property bool powerOpen: overlayActivo === "power"
    readonly property bool clipboardOpen: overlayActivo === "clipboard"
    readonly property bool quickSettingsOpen: overlayActivo === "quicksettings"
    readonly property bool wallpaperOpen: overlayActivo === "wallpaper"
    readonly property bool mediaOpen: overlayActivo === "media"
    readonly property bool trayOpen: overlayActivo === "tray"

    // Hay una ventana a pantalla completa en la pantalla con el foco.
    // El panel multimedia no debe aparecer encima de vídeo a pantalla completa.
    readonly property bool hayPantallaCompleta: {
        var ws = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.activeWorkspace : null
        if (ws && ws.hasFullscreen)
            return true
        var ventana = Hyprland.activeToplevel
        var f = ventana && ventana.lastIpcObject ? ventana.lastIpcObject.fullscreen : 0
        return Number(f || 0) > 0
    }

    onHayPantallaCompletaChanged: {
        if (hayPantallaCompleta && overlayActivo === "media")
            overlayActivo = ""
    }

    // Pantalla con el foco actual (para atajos, IPC, OSD y notificaciones)
    readonly property var pantallaConFoco: {
        var pantallas = Quickshell.screens
        if (!pantallas || pantallas.length === 0)
            return null

        var foco = Hyprland.focusedMonitor
        if (foco) {
            for (var i = 0; i < pantallas.length; i++) {
                if (pantallas[i].name === foco.name)
                    return pantallas[i]
            }
        }
        return pantallas[0]
    }

    // Pantalla donde se muestran los overlays (última barra pulsada)
    property var pantallaOverlay: null

    function pantallaObjetivo(pantalla) {
        if (pantalla)
            return pantalla
        return pantallaConFoco
    }

    // Cierra el panel indicado, solo si es el que está activo.
    function cerrarOverlay(nombre) {
        if (overlayActivo === nombre)
            overlayActivo = ""
    }

    // Cierra todos los paneles y el lanzador.
    function cerrarOverlays() {
        overlayActivo = ""
        launcherOpen = false
    }

    // Abre un panel exclusivo en la pantalla indicada.
    function abrirOverlay(nombre, pantalla) {
        pantallaOverlay = pantallaObjetivo(pantalla)
        overlayActivo = nombre
    }

    // Alterna un panel exclusivo. Al abrirlo se fija su pantalla.
    function alternarOverlay(nombre, pantalla) {
        var abrir = overlayActivo !== nombre
        if (abrir)
            pantallaOverlay = pantallaObjetivo(pantalla)
        overlayActivo = abrir ? nombre : ""
    }

    // Ajustes rápidos: conservan la sección solicitada.
    function abrirAjustes(seccion, pantalla) {
        if (seccion === undefined)
            seccion = "todo"
        launcherOpen = false
        pantallaOverlay = pantallaObjetivo(pantalla)
        quickSettingsSeccion = seccion
        overlayActivo = "quicksettings"
    }

    function alternarAjustes(seccion, pantalla) {
        if (seccion === undefined)
            seccion = "todo"
        var abrir = overlayActivo !== "quicksettings"
            || quickSettingsSeccion !== seccion
        launcherOpen = false
        pantallaOverlay = pantallaObjetivo(pantalla)
        quickSettingsSeccion = seccion
        overlayActivo = abrir ? "quicksettings" : ""
    }

    // Paneles exclusivos sin lógica extra.
    function alternarDashboard(pantalla) {
        alternarOverlay("dashboard", pantalla)
    }

    function alternarCalendario(pantalla) {
        alternarOverlay("calendar", pantalla)
    }

    function alternarNotificaciones(pantalla) {
        alternarOverlay("notifications", pantalla)
    }

    function abrirNotificaciones(pantalla) {
        abrirOverlay("notifications", pantalla)
    }

    // El menú de energía cierra también el lanzador.
    function alternarEnergia(pantalla) {
        var abrir = overlayActivo !== "power"
        launcherOpen = false
        if (abrir)
            pantallaOverlay = pantallaObjetivo(pantalla)
        overlayActivo = abrir ? "power" : ""
    }

    function abrirEnergia(pantalla) {
        launcherOpen = false
        abrirOverlay("power", pantalla)
    }

    // El portapapeles cierra también el lanzador.
    function alternarPortapapeles(pantalla) {
        var abrir = overlayActivo !== "clipboard"
        launcherOpen = false
        if (abrir)
            pantallaOverlay = pantallaObjetivo(pantalla)
        overlayActivo = abrir ? "clipboard" : ""
    }

    function abrirPortapapeles(pantalla) {
        launcherOpen = false
        abrirOverlay("clipboard", pantalla)
    }

    // El selector de fondos cierra también el lanzador.
    function alternarFondos(pantalla) {
        var abrir = overlayActivo !== "wallpaper"
        launcherOpen = false
        if (abrir)
            pantallaOverlay = pantallaObjetivo(pantalla)
        overlayActivo = abrir ? "wallpaper" : ""
    }

    function abrirFondos(pantalla) {
        launcherOpen = false
        abrirOverlay("wallpaper", pantalla)
    }

    // El panel multimedia cierra también el lanzador y no se abre si hay
    // una ventana a pantalla completa.
    function alternarMedios(pantalla) {
        if (overlayActivo === "media") {
            overlayActivo = ""
            return
        }
        if (hayPantallaCompleta)
            return
        launcherOpen = false
        pantallaOverlay = pantallaObjetivo(pantalla)
        overlayActivo = "media"
    }

    function abrirMedios(pantalla) {
        if (hayPantallaCompleta)
            return
        launcherOpen = false
        pantallaOverlay = pantallaObjetivo(pantalla)
        overlayActivo = "media"
    }

    // El lanzador no altera el panel activo (puede convivir con él).
    function alternarLauncher(pantalla) {
        var abrir = !launcherOpen
        if (abrir)
            pantallaOverlay = pantallaObjetivo(pantalla)
        launcherOpen = abrir
    }

    // Estado compartido entre todas las barras y los overlays
    CpuMonitor {
        id: monitorCpu
    }

    AudioMonitor {
        id: monitorAudio
    }

    // Mantiene sincronizados los monitores y workspaces de Hyprland con
    // Quickshell (necesario para la barra y los overlays multipantalla).
    Connections {
        target: Hyprland

        function onRawEvent(event) {
            var n = event.name
            if (n === "focusedmon" || n === "focusedmonv2"
                    || n === "workspace" || n === "workspacev2"
                    || n === "createworkspace" || n === "createworkspacev2"
                    || n === "destroyworkspace" || n === "destroyworkspacev2"
                    || n === "renameworkspace"
                    || n === "monitoradded" || n === "monitoraddedv2"
                    || n === "monitorremoved" || n === "monitorremovedv2")
                refrescarHyprland.restart()
        }
    }

    Timer {
        id: refrescarHyprland

        interval: 30
        repeat: false

        onTriggered: {
            Hyprland.refreshMonitors()
            Hyprland.refreshWorkspaces()
        }
    }

    // Atajo global de Hyprland (requiere bind en la config de Hyprland)
    GlobalShortcut {
        appid: "quickshell"
        name: "launcher"
        description: "Alternar lanzador de aplicaciones"
        onPressed: shellRoot.alternarLauncher()
    }

    // Control alternativo por IPC: qs ipc call launcher toggle
    IpcHandler {
        target: "launcher"

        function toggle() {
            shellRoot.alternarLauncher()
        }

        function open() {
            shellRoot.pantallaOverlay = shellRoot.pantallaObjetivo()
            shellRoot.launcherOpen = true
        }

        function close() {
            shellRoot.launcherOpen = false
        }
    }

    IpcHandler {
        target: "quicksettings"

        function toggle() {
            shellRoot.alternarAjustes("todo")
        }

        function open() {
            shellRoot.abrirAjustes("todo")
        }

        function toggleAudio() {
            shellRoot.alternarAjustes("audio")
        }

        function toggleRed() {
            shellRoot.alternarAjustes("red")
        }

        function toggleSistema() {
            shellRoot.alternarAjustes("sistema")
        }

        function close() {
            shellRoot.cerrarOverlay("quicksettings")
        }
    }

    IpcHandler {
        target: "clipboard"

        function toggle() {
            shellRoot.alternarPortapapeles()
        }

        function open() {
            shellRoot.abrirPortapapeles()
        }

        function close() {
            shellRoot.cerrarOverlay("clipboard")
        }
    }

    IpcHandler {
        target: "tray"

        function toggle() {
            shellRoot.alternarOverlay("tray")
        }

        function open() {
            shellRoot.abrirOverlay("tray")
        }

        function close() {
            shellRoot.cerrarOverlay("tray")
        }
    }

    IpcHandler {
        target: "dashboard"

        function toggle() {
            shellRoot.alternarDashboard()
        }

        function open() {
            shellRoot.abrirOverlay("dashboard")
        }

        function close() {
            shellRoot.cerrarOverlay("dashboard")
        }
    }

    IpcHandler {
        target: "calendar"

        function toggle() {
            shellRoot.alternarCalendario()
        }

        function open() {
            shellRoot.abrirOverlay("calendar")
        }

        function close() {
            shellRoot.cerrarOverlay("calendar")
        }
    }

    IpcHandler {
        target: "notifications"

        function toggle() {
            shellRoot.alternarNotificaciones()
        }

        function open() {
            shellRoot.abrirNotificaciones()
        }

        function close() {
            shellRoot.cerrarOverlay("notifications")
        }
    }

    IpcHandler {
        target: "power"

        function toggle() {
            shellRoot.alternarEnergia()
        }

        function open() {
            shellRoot.abrirEnergia()
        }

        function close() {
            shellRoot.cerrarOverlay("power")
        }
    }

    IpcHandler {
        target: "media"

        function toggle() {
            shellRoot.alternarMedios()
        }

        function open() {
            shellRoot.abrirMedios()
        }

        function close() {
            shellRoot.cerrarOverlay("media")
        }
    }

    // ---------------------------------------------------------------------
    // Fondo de pantalla (waypaper como fuente de verdad)
    // ---------------------------------------------------------------------
    // El shell no dibuja su propio fondo: solo lee el estado de waypaper.
    // awww aplica imágenes y mpvpaper aplica vídeos, siempre en todas las
    // pantallas (monitors = All).
    property var wallpaperRutas: []
    property var wallpaperEntradas: []
    property string wallpaperBackend: ""
    property bool wallpaperDisponible: false

    function actualizarWaypaper(texto) {
        try {
            var datos = JSON.parse(String(texto || ""))
            if (!Array.isArray(datos) || datos.length === 0)
                throw new Error("sin datos")

            var rutas = []
            var entradas = []
            var backend = ""
            for (var i = 0; i < datos.length; i++) {
                var entrada = datos[i] || {}
                var ruta = entrada.wallpaper ? String(entrada.wallpaper) : ""
                if (ruta)
                    rutas.push(ruta)
                if (entrada.backend)
                    backend = String(entrada.backend)
                entradas.push({
                    monitor: String(entrada.monitor || ""),
                    wallpaper: ruta,
                    backend: String(entrada.backend || "")
                })
            }

            shellRoot.wallpaperRutas = rutas
            shellRoot.wallpaperEntradas = entradas
            shellRoot.wallpaperBackend = backend
            shellRoot.wallpaperDisponible = true
        } catch (e) {
            shellRoot.wallpaperRutas = []
            shellRoot.wallpaperEntradas = []
            shellRoot.wallpaperBackend = ""
            shellRoot.wallpaperDisponible = false
        }
    }

    function leerWaypaper() {
        if (!leerWaypaperProceso.running)
            leerWaypaperProceso.running = true
    }

    function abrirWaypaperExterno() {
        if (procesoWaypaper.running)
            return
        procesoWaypaper.command = [Quickshell.shellPath("scripts/waypaper-open")]
        procesoWaypaper.running = true
    }

    function restaurarWaypaper() {
        if (procesoWaypaper.running)
            return
        procesoWaypaper.command = [Quickshell.shellPath("scripts/wallpaper-restore")]
        procesoWaypaper.running = true
    }

    Process {
        id: leerWaypaperProceso

        command: [Quickshell.shellPath("scripts/wallpaper-status")]

        stdout: StdioCollector {
            onStreamFinished: shellRoot.actualizarWaypaper(text)
        }

        onExited: {
            if (exitCode !== 0) {
                shellRoot.wallpaperRutas = []
                shellRoot.wallpaperEntradas = []
                shellRoot.wallpaperBackend = ""
                shellRoot.wallpaperDisponible = false
            }
        }
    }

    Process {
        id: procesoWaypaper

        onExited: shellRoot.leerWaypaper()
    }

    IpcHandler {
        target: "wallpaper"

        // Abre el selector nativo de fondos.
        function open() {
            shellRoot.abrirFondos()
        }

        function toggle() {
            shellRoot.alternarFondos()
        }

        function close() {
            shellRoot.cerrarOverlay("wallpaper")
        }

        // Abre el selector externo de waypaper (respaldo).
        function external() {
            shellRoot.abrirWaypaperExterno()
        }

        // Restaura el último wallpaper configurado en waypaper.
        function restore() {
            shellRoot.restaurarWaypaper()
        }

        // Vuelve a leer el estado sin aplicar cambios.
        function refresh() {
            shellRoot.leerWaypaper()
        }
    }

    // ---------------------------------------------------------------------
    // Barra superior
    // ---------------------------------------------------------------------
    // Una barra por cada pantalla disponible
    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: bar

            required property var modelData
            screen: modelData

            readonly property bool overlayAqui: shellRoot.pantallaOverlay === modelData
            readonly property var workspacesPantalla: {
                var salida = []
                var lista = Hyprland.workspaces.values ?? []
                for (var i = 0; i < lista.length; i++) {
                    if (lista[i].monitor?.name === modelData.name)
                        salida.push(lista[i])
                }
                return salida
            }

            // Posición de la barra
            anchors {
                top: true
                left: true
                right: true
            }

            // Apariencia de la ventana
            implicitHeight: Ui.s(36)
            color: Theme.colBar

            // Distribución en tres zonas: izquierda, centro y derecha
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Ui.s(12)
                anchors.rightMargin: Ui.s(12)
                spacing: Ui.s(8)

                // Zona izquierda: launcher + ventana enfocada
                Item {
                    id: zonaIzquierda

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1

                    RowLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Ui.s(8)

                        // Botón de energía (lado izquierdo)
                        Rectangle {
                            id: powerButton

                            Layout.preferredWidth: Ui.s(30)
                            Layout.preferredHeight: Ui.s(28)
                            Layout.alignment: Qt.AlignVCenter
                            radius: Ui.s(2)
                            transformOrigin: Item.Center
                            scale: powerPointer.pressed ? 0.94 : 1.0
                            color: powerPointer.containsMouse
                                    || (shellRoot.powerOpen && bar.overlayAqui)
                                ? Theme.colHover
                                : Theme.colBarButton
                            border.width: 1
                            border.color: powerPointer.containsMouse
                                    || (shellRoot.powerOpen && bar.overlayAqui)
                                ? Theme.colAccent
                                : Theme.colSoftLine

                            Behavior on color {
                                ColorAnimation { duration: 120 }
                            }
                            Behavior on border.color {
                                ColorAnimation { duration: 120 }
                            }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: 90
                                    easing.type: Easing.OutCubic
                                }
                            }

                            // Icono de encendido dibujado (arco + línea)
                            Canvas {
                                id: powerIcon

                                anchors.centerIn: parent
                                width: Ui.s(15)
                                height: Ui.s(15)

                                property color colorTrazo: powerPointer.containsMouse
                                    || (shellRoot.powerOpen && bar.overlayAqui)
                                    ? Theme.colText
                                    : Theme.colAccent

                                onColorTrazoChanged: requestPaint()
                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()

                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)

                                    var cx = width / 2
                                    var cy = height * 0.56
                                    var r = width * 0.32
                                    var separacion = 0.5

                                    ctx.strokeStyle = colorTrazo
                                    ctx.lineWidth = Math.max(1.4, width * 0.11)
                                    ctx.lineCap = "round"

                                    // Arco con apertura en la parte superior
                                    ctx.beginPath()
                                    ctx.arc(
                                        cx,
                                        cy,
                                        r,
                                        -Math.PI / 2 + separacion,
                                        Math.PI * 1.5 - separacion
                                    )
                                    ctx.stroke()

                                    // Línea vertical superior
                                    ctx.beginPath()
                                    ctx.moveTo(cx, height * 0.08)
                                    ctx.lineTo(cx, cy - r * 0.1)
                                    ctx.stroke()
                                }
                            }

                            MouseArea {
                                id: powerPointer
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: shellRoot.alternarEnergia(bar.screen)
                            }
                        }

                        FocusedWindow {
                            id: ventanaEnfocada

                            pantalla: bar.screen ? bar.screen.name : ""
                            visible: ventanaEnfocada.tieneVentana
                            Layout.fillWidth: true
                            Layout.maximumWidth: Ui.s(280)
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }
                }

                // Zona central: workspaces centrados
                Row {
                    id: workspacesRow

                    Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
                    spacing: Ui.s(6)

                    Repeater {
                        model: bar.workspacesPantalla

                        delegate: Workspace {
                            numero: modelData.id
                            activo: modelData.active

                            alHacerClick: function() {
                                modelData.activate()
                            }
                        }
                    }
                }

                // Zona derecha: indicadores + reloj
                Item {
                    id: zonaDerecha

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1

                    RowLayout {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Ui.s(12)

                        RowLayout {
                            Layout.alignment: Qt.AlignVCenter
                            spacing: Ui.s(8)

                            Cpu {
                                id: cpuIndicador
                                monitor: monitorCpu
                                active: shellRoot.dashboardOpen && bar.overlayAqui
                                onClicked: shellRoot.alternarDashboard(bar.screen)
                            }
                            Battery {
                                clickable: true
                                active: shellRoot.quickSettingsOpen
                                    && shellRoot.quickSettingsSeccion === "sistema"
                                    && bar.overlayAqui
                                onClicked: shellRoot.alternarAjustes("sistema", bar.screen)
                            }
                            NetworkStatus {
                                clickable: true
                                active: shellRoot.quickSettingsOpen
                                    && shellRoot.quickSettingsSeccion === "red"
                                    && bar.overlayAqui
                                onClicked: shellRoot.alternarAjustes("red", bar.screen)
                            }
                            Audio {
                                id: audio
                                monitor: monitorAudio
                                clickable: true
                                active: shellRoot.quickSettingsOpen
                                    && shellRoot.quickSettingsSeccion === "audio"
                                    && bar.overlayAqui
                                onClicked: shellRoot.alternarAjustes("audio", bar.screen)
                            }
                            StatusIcon {
                                id: campana

                                icono: servicioNotificaciones.noLeidas > 0
                                    ? "bell-dot.svg"
                                    : "bell.svg"
                                clickable: true
                                active: shellRoot.notificationsOpen && bar.overlayAqui
                                tooltip: servicioNotificaciones.noLeidas > 0
                                    ? "NOTIFICACIONES · " + servicioNotificaciones.noLeidas + " SIN LEER"
                                    : "NOTIFICACIONES"
                                onClicked: shellRoot.alternarNotificaciones(bar.screen)
                            }
                            TrayDropdown {
                                id: bandeja

                                overlayAbierto: shellRoot.trayOpen && bar.overlayAqui
                                otroOverlayAbierto: shellRoot.overlayActivo !== ""
                                    && shellRoot.overlayActivo !== "tray"

                                onSolicitudAbrir: shellRoot.abrirOverlay("tray", bar.screen)
                                onSolicitudCerrar: shellRoot.cerrarOverlay("tray")
                            }
                        }

                        // Reloj clickeable: abre el calendario
                        Rectangle {
                            id: relojBoton

                            Layout.preferredWidth: reloj.implicitWidth + Ui.s(16)
                            Layout.preferredHeight: Ui.s(28)
                            Layout.alignment: Qt.AlignVCenter

                            radius: Ui.s(2)
                            color: relojPointer.containsMouse
                                    || (shellRoot.calendarOpen && bar.overlayAqui)
                                ? Theme.colHover
                                : "transparent"
                            border.width: Math.max(1, Ui.s(1))
                            border.color: relojPointer.containsMouse
                                    || (shellRoot.calendarOpen && bar.overlayAqui)
                                ? Theme.colAccent
                                : "transparent"

                            transformOrigin: Item.Center
                            scale: relojPointer.pressed ? 0.94 : 1.0

                            Behavior on color {
                                ColorAnimation { duration: 120 }
                            }
                            Behavior on border.color {
                                ColorAnimation { duration: 120 }
                            }
                            Behavior on scale {
                                NumberAnimation {
                                    duration: 90
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Clock {
                                id: reloj
                                anchors.centerIn: parent
                                color: Theme.colText
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(14)
                                font.letterSpacing: Ui.f(0.8)
                            }

                            MouseArea {
                                id: relojPointer

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: shellRoot.alternarCalendario(bar.screen)
                            }
                        }
                    }
                }
            }

            // Línea inferior sutil de la barra
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Math.max(1, Ui.s(1))
                color: Theme.colHover
            }

            // Barra indicadora multimedia: emerge en el borde inferior
            // centrado de la barra superior cuando hay algún reproductor.
            Item {
                id: indicadorMedios

                readonly property bool disponible: !!mediaPanel.jugador
                readonly property bool activo: shellRoot.mediaOpen && bar.overlayAqui
                readonly property bool resaltado: indicadorPointer.containsMouse || activo

                visible: disponible
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter

                width: Ui.s(108)
                height: Ui.s(12)

                Rectangle {
                    id: pistaMedios

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom

                    radius: Ui.s(1)

                    height: indicadorMedios.resaltado
                        ? Math.max(1, Ui.s(8))
                        : Math.max(1, Ui.s(5))

                    color: Theme.colLine

                    Behavior on height {
                        NumberAnimation {
                            duration: 110
                            easing.type: Easing.OutCubic
                        }
                    }

                    // Progreso de la pista activa
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * (indicadorMedios.disponible
                            ? mediaPanel.proporcion
                            : 0)
                        radius: pistaMedios.radius
                        color: mediaPanel.reproduciendo || indicadorMedios.activo
                            ? Theme.colAccent
                            : Theme.colMuted

                        Behavior on color {
                            ColorAnimation { duration: 120 }
                        }
                    }
                }

                MouseArea {
                    id: indicadorPointer

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: shellRoot.alternarMedios(bar.screen)
                }
            }

        }
    }

    // OSD globales: se muestran en la pantalla con el foco actual
    VolumeOSD {
        screen: shellRoot.pantallaConFoco
        volumen: monitorAudio.volumen
        silenciado: monitorAudio.silenciado
        fuenteAudio: monitorAudio
    }

    BrightnessOSD {
        screen: shellRoot.pantallaConFoco
    }

    KeyboardOSD {
        screen: shellRoot.pantallaConFoco
    }

    // Escala automática según la densidad lógica de la pantalla con foco
    Binding {
        target: Ui
        property: "autoFactor"
        value: {
            var pantallaActual = shellRoot.pantallaConFoco
            var density = pantallaActual ? pantallaActual.logicalPixelDensity : 0
            return density > 0 ? density / Ui.referenceDensity : 1.0
        }
    }

    // ---------------------------------------------------------------------
    // Overlay del panel de ajustes rápidos
    // ---------------------------------------------------------------------
    QuickSettingsPanel {
        id: quickSettings

        screen: shellRoot.pantallaOverlay ?? shellRoot.pantallaConFoco
        open: shellRoot.quickSettingsOpen
        seccion: shellRoot.quickSettingsSeccion
        monitorAudio: monitorAudio

        onOpenChanged: {
            if (quickSettings.open)
                shellRoot.leerWaypaper()
        }

        onCloseRequested: shellRoot.cerrarOverlay("quicksettings")

        onOpenPowerMenu: shellRoot.abrirEnergia(quickSettings.screen)
    }

    // ---------------------------------------------------------------------
    // Overlay del selector nativo de fondos
    // ---------------------------------------------------------------------
    WallpaperSelector {
        id: wallpaperSelector

        screen: shellRoot.pantallaOverlay ?? shellRoot.pantallaConFoco
        open: shellRoot.wallpaperOpen
        entradasActuales: shellRoot.wallpaperEntradas
        backendActual: shellRoot.wallpaperBackend

        onOpenChanged: {
            if (open)
                shellRoot.leerWaypaper()
        }

        onCloseRequested: shellRoot.cerrarOverlay("wallpaper")

        onWallpaperChanged: shellRoot.leerWaypaper()
    }

    // ---------------------------------------------------------------------
    // Overlay del panel multimedia
    // ---------------------------------------------------------------------
    MediaPanel {
        id: mediaPanel

        screen: shellRoot.pantallaOverlay ?? shellRoot.pantallaConFoco
        open: shellRoot.mediaOpen
        onCloseRequested: shellRoot.cerrarOverlay("media")
    }

    // ---------------------------------------------------------------------
    // Overlay del dashboard del sistema
    // ---------------------------------------------------------------------
    SystemDashboard {
        id: systemDashboard

        screen: shellRoot.pantallaOverlay ?? shellRoot.pantallaConFoco
        open: shellRoot.dashboardOpen
        cpuPorcentaje: monitorCpu.porcentaje
        nucleos: monitorCpu.nucleos

        onCloseRequested: shellRoot.cerrarOverlay("dashboard")
    }

    // ---------------------------------------------------------------------
    // Overlay del calendario
    // ---------------------------------------------------------------------
    CalendarPopup {
        id: calendarPopup

        screen: shellRoot.pantallaOverlay ?? shellRoot.pantallaConFoco
        open: shellRoot.calendarOpen
        onCloseRequested: shellRoot.cerrarOverlay("calendar")
    }

    // ---------------------------------------------------------------------
    // Overlay del historial del portapapeles
    // ---------------------------------------------------------------------
    ClipboardPopup {
        id: clipboardPopup

        screen: shellRoot.pantallaOverlay ?? shellRoot.pantallaConFoco
        open: shellRoot.clipboardOpen
        onCloseRequested: shellRoot.cerrarOverlay("clipboard")
    }

    // ---------------------------------------------------------------------
    // Overlay del menú de energía
    // ---------------------------------------------------------------------
    PowerMenu {
        id: powerMenu

        screen: shellRoot.pantallaOverlay ?? shellRoot.pantallaConFoco
        open: shellRoot.powerOpen
        onCloseRequested: shellRoot.cerrarOverlay("power")
    }

    // ---------------------------------------------------------------------
    // Servicio y overlays de notificaciones
    // ---------------------------------------------------------------------
    NotificationService {
        id: servicioNotificaciones
    }

    Connections {
        target: servicioNotificaciones

        function onNotificacionRecibida() {
            if (shellRoot.notificationsOpen)
                servicioNotificaciones.marcarLeidas()
        }
    }

    NotificationCenter {
        id: notificationCenter

        screen: shellRoot.pantallaOverlay ?? shellRoot.pantallaConFoco
        open: shellRoot.notificationsOpen
        notificaciones: servicioNotificaciones.notificaciones
        noLeidas: servicioNotificaciones.noLeidas
        noMolestar: servicioNotificaciones.noMolestar

        onNoMolestarRequested: function(valor) {
            servicioNotificaciones.noMolestar = valor
        }

        onOpenChanged: {
            if (open)
                servicioNotificaciones.marcarLeidas()
        }

        onCloseRequested: shellRoot.cerrarOverlay("notifications")

        onDismissRequested: function(notif) {
            servicioNotificaciones.descartar(notif)
        }

        onClearRequested: servicioNotificaciones.limpiarTodo()
    }

    NotificationToasts {
        id: notificationToasts

        screen: shellRoot.pantallaConFoco
        entrada: servicioNotificaciones.toasts
        suprimir: shellRoot.notificationsOpen || servicioNotificaciones.noMolestar

        onCerrarToast: function(notif) {
            servicioNotificaciones.quitarToast(notif)
        }

        onDescartar: function(notif) {
            servicioNotificaciones.descartar(notif)
        }

        onAbrirCentro: shellRoot.abrirNotificaciones(notificationToasts.screen)
    }

    // ---------------------------------------------------------------------
    // Overlay del lanzador de aplicaciones
    // ---------------------------------------------------------------------
    PanelWindow {
        id: launcherOverlay

        screen: shellRoot.pantallaOverlay ?? shellRoot.pantallaConFoco
        visible: shellRoot.launcherOpen
        color: "transparent"

        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }

        exclusionMode: ExclusionMode.Ignore
        aboveWindows: true
        focusable: shellRoot.launcherOpen

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-launcher"
        WlrLayershell.keyboardFocus: shellRoot.launcherOpen
            ? WlrKeyboardFocus.Exclusive
            : WlrKeyboardFocus.None

        // Fondo atenuado; clic fuera cierra el lanzador
        Rectangle {
            anchors.fill: parent
            color: Theme.colScrim

            MouseArea {
                anchors.fill: parent
                onClicked: shellRoot.launcherOpen = false
            }
        }

        AppLauncher {
            id: launcher
            anchors.centerIn: parent
            open: shellRoot.launcherOpen
            availableWidth: launcherOverlay.width
            availableHeight: launcherOverlay.height

            onCloseRequested: shellRoot.launcherOpen = false
        }

        onVisibleChanged: {
            if (visible)
                Qt.callLater(launcher.focusSearch)
        }
    }
}
