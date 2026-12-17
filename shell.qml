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

    function cerrarOverlays() {
        dashboardOpen = false
        calendarOpen = false
        notificationsOpen = false
        powerOpen = false
        clipboardOpen = false
        launcherOpen = false
    }

    function abrirAjustes(seccion) {
        if (seccion === undefined)
            seccion = "todo"
        cerrarOverlays()
        quickSettingsSeccion = seccion
        quickSettingsOpen = true
    }

    function alternarAjustes(seccion) {
        if (seccion === undefined)
            seccion = "todo"
        var abrir = !quickSettingsOpen || quickSettingsSeccion !== seccion
        cerrarOverlays()
        quickSettingsSeccion = seccion
        quickSettingsOpen = abrir
    }

    // Abre una sección cerrando las demás (overlays exclusivos)
    function alternarDashboard() {
        var abrir = !dashboardOpen
        calendarOpen = false
        notificationsOpen = false
        powerOpen = false
        clipboardOpen = false
        quickSettingsOpen = false
        dashboardOpen = abrir
    }

    function alternarCalendario() {
        var abrir = !calendarOpen
        dashboardOpen = false
        notificationsOpen = false
        powerOpen = false
        clipboardOpen = false
        quickSettingsOpen = false
        calendarOpen = abrir
    }

    function alternarNotificaciones() {
        var abrir = !notificationsOpen
        dashboardOpen = false
        calendarOpen = false
        powerOpen = false
        clipboardOpen = false
        quickSettingsOpen = false
        notificationsOpen = abrir
    }

    function abrirNotificaciones() {
        dashboardOpen = false
        calendarOpen = false
        powerOpen = false
        clipboardOpen = false
        quickSettingsOpen = false
        notificationsOpen = true
    }

    function alternarEnergia() {
        var abrir = !powerOpen
        dashboardOpen = false
        calendarOpen = false
        notificationsOpen = false
        launcherOpen = false
        clipboardOpen = false
        quickSettingsOpen = false
        powerOpen = abrir
    }

    function alternarPortapapeles() {
        var abrir = !clipboardOpen
        dashboardOpen = false
        calendarOpen = false
        notificationsOpen = false
        powerOpen = false
        launcherOpen = false
        quickSettingsOpen = false
        clipboardOpen = abrir
    }

    // Atajo global de Hyprland (requiere bind en la config de Hyprland)
    GlobalShortcut {
        appid: "quickshell"
        name: "launcher"
        description: "Alternar lanzador de aplicaciones"
        onPressed: shellRoot.launcherOpen = !shellRoot.launcherOpen
    }

    // Control alternativo por IPC: qs ipc call launcher toggle
    IpcHandler {
        target: "launcher"

        function toggle() {
            shellRoot.launcherOpen = !shellRoot.launcherOpen
        }

        function open() {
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
            shellRoot.clipboardOpen = true
        }

        function close() {
            shellRoot.clipboardOpen = false
        }
    }

    // ---------------------------------------------------------------------
    // Barra superior
    // ---------------------------------------------------------------------
    PanelWindow {
        id: bar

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
                        color: powerPointer.containsMouse || shellRoot.powerOpen
                            ? "#2E2C28"
                            : "#292929"
                        border.width: 1
                        border.color: powerPointer.containsMouse || shellRoot.powerOpen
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
                                || shellRoot.powerOpen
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
                            onClicked: shellRoot.alternarEnergia()
                        }
                    }

                    FocusedWindow {
                        id: ventanaEnfocada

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
                    model: Hyprland.workspaces

                    delegate: Workspace {
                        numero: modelData.id
                        activo: modelData.focused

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
                            active: shellRoot.dashboardOpen
                            onClicked: shellRoot.alternarDashboard()
                        }
                        Battery {
                            clickable: true
                            active: shellRoot.quickSettingsOpen
                                && shellRoot.quickSettingsSeccion === "sistema"
                            onClicked: shellRoot.alternarAjustes("sistema")
                        }
                        NetworkStatus {
                            clickable: true
                            active: shellRoot.quickSettingsOpen
                                && shellRoot.quickSettingsSeccion === "red"
                            onClicked: shellRoot.alternarAjustes("red")
                        }
                        Audio {
                            id: audio
                            clickable: true
                            active: shellRoot.quickSettingsOpen
                                && shellRoot.quickSettingsSeccion === "audio"
                            onClicked: shellRoot.alternarAjustes("audio")
                        }
                        StatusIcon {
                            id: campana

                            icono: servicioNotificaciones.noLeidas > 0
                                ? "bell-dot.svg"
                                : "bell.svg"
                            clickable: true
                            active: shellRoot.notificationsOpen
                            tooltip: servicioNotificaciones.noLeidas > 0
                                ? "NOTIFICACIONES · " + servicioNotificaciones.noLeidas + " SIN LEER"
                                : "NOTIFICACIONES"
                            onClicked: shellRoot.alternarNotificaciones()
                        }
                    }

                    // Reloj clickeable: abre el calendario
                    Rectangle {
                        id: relojBoton

                        Layout.preferredWidth: reloj.implicitWidth + Ui.s(16)
                        Layout.preferredHeight: Ui.s(28)
                        Layout.alignment: Qt.AlignVCenter

                        radius: Ui.s(2)
                        color: relojPointer.containsMouse || shellRoot.calendarOpen
                            ? "#2E2C28"
                            : "transparent"
                        border.width: Math.max(1, Ui.s(1))
                        border.color: relojPointer.containsMouse || shellRoot.calendarOpen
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
                            font.family: "monospace"
                            font.pixelSize: Ui.s(14)
                            font.letterSpacing: Ui.f(0.8)
                        }

                        MouseArea {
                            id: relojPointer

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.alternarCalendario()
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

        VolumeOSD{
            volumen: audio.volumen
            silenciado: audio.silenciado
            fuenteAudio: audio
        }

        BrightnessOSD {}
    }

    // Escala automática según la densidad lógica de la pantalla de la barra
    Binding {
        target: Ui
        property: "autoFactor"
        value: {
            var density = bar.screen ? bar.screen.logicalPixelDensity : 0
            return density > 0 ? density / Ui.referenceDensity : 1.0
        }
    }

    // ---------------------------------------------------------------------
    // Overlay del panel de ajustes rápidos
    // ---------------------------------------------------------------------
    QuickSettingsPanel {
        id: quickSettings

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
            shellRoot.powerOpen = true
        }
    }

    // ---------------------------------------------------------------------
    // Overlay del dashboard del sistema
    // ---------------------------------------------------------------------
    SystemDashboard {
        id: systemDashboard

        open: shellRoot.dashboardOpen
        cpuPorcentaje: cpuIndicador.porcentaje
        nucleos: cpuIndicador.nucleos

        onCloseRequested: shellRoot.dashboardOpen = false
    }

    // ---------------------------------------------------------------------
    // Overlay del calendario
    // ---------------------------------------------------------------------
    CalendarPopup {
        id: calendarPopup

        open: shellRoot.calendarOpen
        onCloseRequested: shellRoot.calendarOpen = false
    }

    // ---------------------------------------------------------------------
    // Overlay del historial del portapapeles
    // ---------------------------------------------------------------------
    ClipboardPopup {
        id: clipboardPopup

        open: shellRoot.clipboardOpen
        onCloseRequested: shellRoot.clipboardOpen = false
    }

    // ---------------------------------------------------------------------
    // Overlay del menú de energía
    // ---------------------------------------------------------------------
    PowerMenu {
        id: powerMenu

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

        entrada: servicioNotificaciones.toasts
        suprimir: shellRoot.notificationsOpen || servicioNotificaciones.noMolestar

        onCerrarToast: function(notif) {
            servicioNotificaciones.quitarToast(notif)
        }

        onDescartar: function(notif) {
            servicioNotificaciones.descartar(notif)
        }

        onAbrirCentro: shellRoot.abrirNotificaciones()
    }

    // ---------------------------------------------------------------------
    // Overlay del lanzador de aplicaciones
    // ---------------------------------------------------------------------
    PanelWindow {
        id: launcherOverlay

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
