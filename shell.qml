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

    // Fondo de pantalla animado (vídeo en bucle, silenciado, una superficie por monitor)
    VideoWallpaper {
        id: videoWallpaper
    }

    // Estado global del lanzador, compartido entre la barra y el overlay
    property bool launcherOpen: false

    // Estado del dashboard del sistema
    property bool dashboardOpen: false

    // Estado del calendario del reloj
    property bool calendarOpen: false

    // Estado del centro de notificaciones
    property bool notificationsOpen: false

    // Estado del menú de energía
    property bool powerOpen: false

    // Estado del historial del portapapeles
    property bool clipboardOpen: false

    // Estado del panel de ajustes rápidos
    property bool quickSettingsOpen: false
    // Sección visible del panel: "todo", "audio", "red" o "sistema"
    property string quickSettingsSeccion: "todo"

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

    function cerrarOverlays() {
        dashboardOpen = false
        calendarOpen = false
        notificationsOpen = false
        powerOpen = false
        clipboardOpen = false
        launcherOpen = false
    }

    function abrirAjustes(seccion, pantalla) {
        if (seccion === undefined)
            seccion = "todo"
        cerrarOverlays()
        pantallaOverlay = pantallaObjetivo(pantalla)
        quickSettingsSeccion = seccion
        quickSettingsOpen = true
    }

    function alternarAjustes(seccion, pantalla) {
        if (seccion === undefined)
            seccion = "todo"
        var abrir = !quickSettingsOpen || quickSettingsSeccion !== seccion
        cerrarOverlays()
        pantallaOverlay = pantallaObjetivo(pantalla)
        quickSettingsSeccion = seccion
        quickSettingsOpen = abrir
    }

    // Abre una sección cerrando las demás (overlays exclusivos)
    function alternarDashboard(pantalla) {
        var abrir = !dashboardOpen
        calendarOpen = false
        notificationsOpen = false
        powerOpen = false
        clipboardOpen = false
        quickSettingsOpen = false
        pantallaOverlay = pantallaObjetivo(pantalla)
        dashboardOpen = abrir
    }

    function alternarCalendario(pantalla) {
        var abrir = !calendarOpen
        dashboardOpen = false
        notificationsOpen = false
        powerOpen = false
        clipboardOpen = false
        quickSettingsOpen = false
        pantallaOverlay = pantallaObjetivo(pantalla)
        calendarOpen = abrir
    }

    function alternarNotificaciones(pantalla) {
        var abrir = !notificationsOpen
        dashboardOpen = false
        calendarOpen = false
        powerOpen = false
        clipboardOpen = false
        quickSettingsOpen = false
        pantallaOverlay = pantallaObjetivo(pantalla)
        notificationsOpen = abrir
    }

    function abrirNotificaciones(pantalla) {
        dashboardOpen = false
        calendarOpen = false
        powerOpen = false
        clipboardOpen = false
        quickSettingsOpen = false
        pantallaOverlay = pantallaObjetivo(pantalla)
        notificationsOpen = true
    }

    function alternarEnergia(pantalla) {
        var abrir = !powerOpen
        dashboardOpen = false
        calendarOpen = false
        notificationsOpen = false
        launcherOpen = false
        clipboardOpen = false
        quickSettingsOpen = false
        pantallaOverlay = pantallaObjetivo(pantalla)
        powerOpen = abrir
    }

    function alternarPortapapeles(pantalla) {
        var abrir = !clipboardOpen
        dashboardOpen = false
        calendarOpen = false
        notificationsOpen = false
        powerOpen = false
        launcherOpen = false
        quickSettingsOpen = false
        pantallaOverlay = pantallaObjetivo(pantalla)
        clipboardOpen = abrir
    }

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
            shellRoot.quickSettingsOpen = false
        }
    }

    IpcHandler {
        target: "clipboard"

        function toggle() {
            shellRoot.alternarPortapapeles()
        }

        function open() {
            shellRoot.dashboardOpen = false
            shellRoot.calendarOpen = false
            shellRoot.notificationsOpen = false
            shellRoot.powerOpen = false
            shellRoot.launcherOpen = false
            shellRoot.quickSettingsOpen = false
            shellRoot.pantallaOverlay = shellRoot.pantallaObjetivo()
            shellRoot.clipboardOpen = true
        }

        function close() {
            shellRoot.clipboardOpen = false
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
            color: "#171717"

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
                                ? "#2E2C28"
                                : "#292929"
                            border.width: 1
                            border.color: powerPointer.containsMouse
                                    || (shellRoot.powerOpen && bar.overlayAqui)
                                ? "#A58B65"
                                : "#3A3833"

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
                                    ? "#C8B99F"
                                    : "#A58B65"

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
                                ? "#2E2C28"
                                : "transparent"
                            border.width: Math.max(1, Ui.s(1))
                            border.color: relojPointer.containsMouse
                                    || (shellRoot.calendarOpen && bar.overlayAqui)
                                ? "#A58B65"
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
                                color: "#C8B99F"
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
                color: "#2E2C28"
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

        onCloseRequested: shellRoot.quickSettingsOpen = false

        onOpenPowerMenu: {
            shellRoot.quickSettingsOpen = false
            shellRoot.dashboardOpen = false
            shellRoot.calendarOpen = false
            shellRoot.notificationsOpen = false
            shellRoot.clipboardOpen = false
            shellRoot.launcherOpen = false
            shellRoot.pantallaOverlay = quickSettings.screen
            shellRoot.powerOpen = true
        }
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

        onCloseRequested: shellRoot.dashboardOpen = false
    }

    // ---------------------------------------------------------------------
    // Overlay del calendario
    // ---------------------------------------------------------------------
    CalendarPopup {
        id: calendarPopup

        screen: shellRoot.pantallaOverlay ?? shellRoot.pantallaConFoco
        open: shellRoot.calendarOpen
        onCloseRequested: shellRoot.calendarOpen = false
    }

    // ---------------------------------------------------------------------
    // Overlay del historial del portapapeles
    // ---------------------------------------------------------------------
    ClipboardPopup {
        id: clipboardPopup

        screen: shellRoot.pantallaOverlay ?? shellRoot.pantallaConFoco
        open: shellRoot.clipboardOpen
        onCloseRequested: shellRoot.clipboardOpen = false
    }

    // ---------------------------------------------------------------------
    // Overlay del menú de energía
    // ---------------------------------------------------------------------
    PowerMenu {
        id: powerMenu

        screen: shellRoot.pantallaOverlay ?? shellRoot.pantallaConFoco
        open: shellRoot.powerOpen
        onCloseRequested: shellRoot.powerOpen = false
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

        onCloseRequested: shellRoot.notificationsOpen = false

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
            color: "#990C0C0B"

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
