pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import "../components"

// Panel multimedia YoRHa.
// Tarjeta ancha que emerge del borde de la barra superior centrada, con
// portada, datos de la pista, progreso, controles MPRIS y lista de
// reproductores. Se abre solo por clic en la barra indicadora del borde
// (o por IPC) y no persiste estado.
PanelWindow {
    id: panel

    property bool open: false
    property bool cerrando: false

    signal closeRequested()

    // Lista de reproductores MPRIS detectados y elección de sesión.
    property var jugadores: []
    property string jugadorElegido: ""

    // Posición estimada localmente para no depender de que el reproductor
    // emita actualizaciones continuas de Position.
    property real posicion: 0
    property real duracion: 0
    property real posicionReferencia: 0
    property double marcaReferencia: 0

    readonly property int anchoTarjeta: Math.min(Ui.s(880), width - Ui.s(32))
    readonly property int altoTarjeta: Ui.s(244)

    // Reproductor activo: el elegido por el usuario o, si no hay elección,
    // el que esté sonando o el primero de la lista.
    readonly property var jugador: {
        var lista = jugadores || []
        if (jugadorElegido.length > 0) {
            for (var i = 0; i < lista.length; ++i) {
                if (String(lista[i].dbusName || "") === jugadorElegido)
                    return lista[i]
            }
        }
        for (var j = 0; j < lista.length; ++j) {
            if (lista[j] && lista[j].isPlaying)
                return lista[j]
        }
        return lista.length > 0 ? lista[0] : null
    }

    readonly property bool reproduciendo: !!jugador && jugador.isPlaying === true
    readonly property bool puedeControlar: !!jugador && jugador.canControl === true

    readonly property string titulo: {
        if (!jugador)
            return ""
        var t = Ui.unaLinea(jugador.trackTitle || "")
        return t.length > 0 ? t : "SIN TÍTULO"
    }

    readonly property string artista: {
        if (!jugador)
            return ""
        var a = Ui.unaLinea(jugador.trackArtist || "")
        if (a.length === 0 && jugador.trackArtists && jugador.trackArtists.length > 0) {
            var partes = []
            for (var i = 0; i < jugador.trackArtists.length; ++i)
                partes.push(String(jugador.trackArtists[i]))
            a = Ui.unaLinea(partes.join(", "))
        }
        return a.length > 0 ? a : "ARTISTA DESCONOCIDO"
    }

    readonly property string album: jugador
        ? Ui.unaLinea(jugador.trackAlbum || "")
        : ""

    readonly property string identidad: {
        if (!jugador)
            return ""
        var t = String(jugador.identity || jugador.desktopEntry || "").trim()
        if (t.length === 0)
            t = String(jugador.dbusName || "MPRIS").split(".")[0]
        return t.toUpperCase()
    }

    readonly property string caratula: {
        if (!jugador)
            return ""
        var url = String(jugador.trackArtUrl || "").trim()
        if (url.length >= 2 && url.charAt(0) === '"' && url.charAt(url.length - 1) === '"')
            url = url.slice(1, -1)
        if (url.length === 0)
            return ""
        if (url.charAt(0) === "/")
            return "file://" + url
        return url
    }

    readonly property string textoEstado: estadoDe(jugador)

    readonly property real proporcion: duracion > 0
        ? Math.max(0, Math.min(1, posicion / duracion))
        : 0

    readonly property bool pantallaCompleta: {
        var ws = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.activeWorkspace : null
        if (ws && ws.hasFullscreen)
            return true
        var ventana = Hyprland.activeToplevel
        var f = ventana && ventana.lastIpcObject ? ventana.lastIpcObject.fullscreen : 0
        return Number(f || 0) > 0
    }

    function estadoDe(j) {
        if (!j)
            return "SIN REPRODUCTOR"
        if (j.isPlaying)
            return "REPRODUCIENDO"
        if (Number(j.playbackState) === 2)
            return "PAUSADO"
        return "DETENIDO"
    }

    function estadoCortoDe(j) {
        if (!j)
            return ""
        if (j.isPlaying)
            return "EN CURSO"
        if (Number(j.playbackState) === 2)
            return "PAUSA"
        return "DETENIDO"
    }

    function mismoJugador(a, b) {
        if (!a || !b)
            return false
        if (a === b)
            return true
        var da = String(a.dbusName || "")
        var db = String(b.dbusName || "")
        return da.length > 0 && da === db
    }

    function esJugadorActivo(j) {
        return mismoJugador(panel.jugador, j)
    }

    function actualizarJugadores() {
        var lista = []
        var valores = Mpris.players ? Mpris.players.values : []
        if (valores) {
            for (var i = 0; i < valores.length; ++i) {
                if (valores[i])
                    lista.push(valores[i])
            }
        }
        jugadores = lista

        if (jugadorElegido.length > 0) {
            var existe = false
            for (var j = 0; j < lista.length; ++j) {
                if (String(lista[j].dbusName || "") === jugadorElegido) {
                    existe = true
                    break
                }
            }
            if (!existe)
                jugadorElegido = ""
        }

        sincronizarPosicion()
    }

    function seleccionarJugador(j) {
        if (!j)
            return
        jugadorElegido = String(j.dbusName || "")
        sincronizarPosicion()
    }

    function posicionEstimada() {
        if (!jugador)
            return 0
        if (!reproduciendo)
            return posicionReferencia
        var estimada = posicionReferencia + (Date.now() - marcaReferencia) / 1000
        if (duracion > 0)
            estimada = Math.min(estimada, duracion)
        return Math.max(0, estimada)
    }

    function sincronizarPosicion() {
        var j = jugador
        if (!j) {
            duracion = 0
            posicion = 0
            posicionReferencia = 0
            marcaReferencia = Date.now()
            return
        }

        var d = Number(j.length) || 0
        if (!j.lengthSupported || !isFinite(d) || d < 0)
            d = 0
        duracion = d

        var p = Number(j.position) || 0
        if (!j.positionSupported || !isFinite(p) || p < 0)
            p = 0
        if (d > 0)
            p = Math.min(p, d)

        posicionReferencia = p
        marcaReferencia = Date.now()
        posicion = p
    }

    function actualizarDuracion() {
        var j = jugador
        if (!j) {
            duracion = 0
            return
        }
        var d = Number(j.length) || 0
        if (!j.lengthSupported || !isFinite(d) || d < 0)
            d = 0
        duracion = d
        if (duracion > 0) {
            if (posicion > duracion)
                posicion = duracion
            if (posicionReferencia > duracion)
                posicionReferencia = duracion
        }
    }

    function buscar(segundos) {
        var j = jugador
        if (!j || !j.canSeek || !j.positionSupported || duracion <= 0)
            return
        var objetivo = Math.max(0, Math.min(duracion, segundos))
        try {
            j.position = objetivo
        } catch (e) {
            return
        }
        posicionReferencia = objetivo
        marcaReferencia = Date.now()
        posicion = objetivo
    }

    function alternarReproduccion() {
        var j = jugador
        if (!j || !j.canControl)
            return
        if (j.canTogglePlaying) {
            j.togglePlaying()
            return
        }
        if (j.isPlaying) {
            if (j.canPause)
                j.pause()
        } else if (j.canPlay) {
            j.play()
        }
    }

    function anterior() {
        if (jugador && jugador.canControl && jugador.canGoPrevious)
            jugador.previous()
    }

    function siguiente() {
        if (jugador && jugador.canControl && jugador.canGoNext)
            jugador.next()
    }

    function alternarAleatorio() {
        var j = jugador
        if (!j || !j.canControl || !j.shuffleSupported)
            return
        j.shuffle = !j.shuffle
    }

    function ciclarBucle() {
        var j = jugador
        if (!j || !j.canControl || !j.loopSupported)
            return
        var actual = Number(j.loopState) || 0
        j.loopState = actual >= 2 ? 0 : actual + 1
    }

    function formatearTiempo(segundos, vacio) {
        if (!isFinite(segundos) || segundos < 0)
            return vacio
        var total = Math.floor(segundos)
        var horas = Math.floor(total / 3600)
        var minutos = Math.floor((total % 3600) / 60)
        var seg = total % 60
        var ss = seg < 10 ? "0" + seg : String(seg)
        if (horas > 0) {
            var mm = minutos < 10 ? "0" + minutos : String(minutos)
            return horas + ":" + mm + ":" + ss
        }
        return minutos + ":" + ss
    }

    function textoDuracion() {
        return duracion > 0 ? formatearTiempo(duracion, "--:--") : "--:--"
    }

    function dosDigitos(n) {
        return n < 10 ? "0" + n : String(n)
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
    WlrLayershell.namespace: "quickshell-media"
    WlrLayershell.keyboardFocus: open
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    Component.onCompleted: actualizarJugadores()

    Connections {
        target: Mpris.players

        function onValuesChanged() {
            panel.actualizarJugadores()
        }
    }

    Connections {
        target: panel.jugador

        function onTrackChanged() {
            panel.sincronizarPosicion()
        }

        function onMetadataChanged() {
            panel.sincronizarPosicion()
        }

        function onPlaybackStateChanged() {
            panel.sincronizarPosicion()
        }

        function onIsPlayingChanged() {
            panel.sincronizarPosicion()
        }

        function onLengthChanged() {
            panel.actualizarDuracion()
        }

        function onPositionChanged() {
            if (!panel.jugador)
                return
            var real = Number(panel.jugador.position) || 0
            var estimada = panel.posicionEstimada()
            if (!panel.reproduciendo || Math.abs(real - estimada) > 1.5)
                panel.sincronizarPosicion()
        }
    }

    onJugadorChanged: sincronizarPosicion()

    onPantallaCompletaChanged: {
        if (pantallaCompleta && (open || cerrando))
            closeRequested()
    }

    onOpenChanged: {
        if (open) {
            cerrarTimer.stop()
            cerrando = false
            actualizarJugadores()
            Qt.callLater(function() {
                backdrop.forceActiveFocus()
            })
        } else if (!cerrando) {
            cerrando = true
            cerrarTimer.restart()
        }
    }

    Timer {
        id: cerrarTimer

        interval: 210
        repeat: false

        onTriggered: panel.cerrando = false
    }

    Timer {
        id: tick

        interval: 500
        repeat: true
        running: panel.open && panel.reproduciendo && panel.duracion > 0

        onTriggered: panel.posicion = panel.posicionEstimada()
    }

    // Botón de control con icono dibujado en Canvas.
    component BotonControl: Rectangle {
        id: boton

        property string tipo: "play"
        property bool activo: false
        property bool habilitado: true
        property bool principal: false
        property string marca: ""

        signal clicked()

        width: principal ? Ui.s(42) : Ui.s(30)
        height: principal ? Ui.s(42) : Ui.s(30)
        radius: Ui.s(2)

        color: principal
            ? (habilitado
                ? (pointer.containsMouse ? Theme.colBright : Theme.colAccent)
                : Theme.colSoftLine)
            : (activo
                ? Theme.colActiveBg
                : (pointer.containsMouse && habilitado ? Theme.colHover : "transparent"))
        border.width: principal ? 0 : Math.max(1, Ui.s(1))
        border.color: activo
            ? Theme.colAccent
            : (pointer.containsMouse && habilitado ? Theme.colAccent : "transparent")
        opacity: habilitado ? 1 : 0.32
        transformOrigin: Item.Center
        scale: pointer.pressed && habilitado ? 0.94 : 1.0

        Behavior on color {
            ColorAnimation { duration: 110 }
        }
        Behavior on border.color {
            ColorAnimation { duration: 110 }
        }
        Behavior on scale {
            NumberAnimation {
                duration: 90
                easing.type: Easing.OutCubic
            }
        }

        Canvas {
            id: iconoControl

            anchors.centerIn: parent
            width: boton.principal ? Ui.s(17) : Ui.s(15)
            height: width

            property string tipo: boton.tipo
            property color colorIcono: boton.principal
                ? Theme.colBackground
                : (boton.activo ? Theme.colAccent : Theme.colText)

            onTipoChanged: requestPaint()
            onColorIconoChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)

                var s = width
                var lw = Math.max(1.35, s * 0.115)

                ctx.fillStyle = colorIcono
                ctx.strokeStyle = colorIcono
                ctx.lineWidth = lw
                ctx.lineCap = "square"
                ctx.lineJoin = "miter"

                function poligono(puntos) {
                    ctx.beginPath()
                    ctx.moveTo(puntos[0][0] * s, puntos[0][1] * s)
                    for (var i = 1; i < puntos.length; ++i)
                        ctx.lineTo(puntos[i][0] * s, puntos[i][1] * s)
                    ctx.closePath()
                    ctx.fill()
                }

                function linea(puntos) {
                    ctx.beginPath()
                    ctx.moveTo(puntos[0][0] * s, puntos[0][1] * s)
                    for (var i = 1; i < puntos.length; ++i)
                        ctx.lineTo(puntos[i][0] * s, puntos[i][1] * s)
                    ctx.stroke()
                }

                if (tipo === "play") {
                    poligono([[0.32, 0.18], [0.32, 0.82], [0.82, 0.50]])
                } else if (tipo === "pause") {
                    ctx.fillRect(0.27 * s, 0.18 * s, 0.17 * s, 0.64 * s)
                    ctx.fillRect(0.56 * s, 0.18 * s, 0.17 * s, 0.64 * s)
                } else if (tipo === "prev") {
                    ctx.fillRect(0.18 * s, 0.22 * s, 0.10 * s, 0.56 * s)
                    poligono([[0.82, 0.18], [0.82, 0.82], [0.36, 0.50]])
                } else if (tipo === "next") {
                    poligono([[0.18, 0.18], [0.18, 0.82], [0.64, 0.50]])
                    ctx.fillRect(0.72 * s, 0.22 * s, 0.10 * s, 0.56 * s)
                } else if (tipo === "shuffle") {
                    linea([[0.12, 0.30], [0.36, 0.30], [0.64, 0.70], [0.88, 0.70]])
                    linea([[0.76, 0.58], [0.88, 0.70], [0.76, 0.82]])
                    linea([[0.12, 0.70], [0.36, 0.70], [0.64, 0.30], [0.88, 0.30]])
                    linea([[0.76, 0.18], [0.88, 0.30], [0.76, 0.42]])
                } else if (tipo === "repeat") {
                    linea([[0.18, 0.58], [0.18, 0.34], [0.82, 0.34]])
                    linea([[0.70, 0.22], [0.82, 0.34], [0.70, 0.46]])
                    linea([[0.82, 0.42], [0.82, 0.66], [0.18, 0.66]])
                    linea([[0.30, 0.54], [0.18, 0.66], [0.30, 0.78]])
                }
            }
        }

        // Distintivo de bucle: 1 = pista, ∞ = lista
        Text {
            visible: boton.marca.length > 0
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: Ui.s(3)
            anchors.bottomMargin: Ui.s(1)
            text: boton.marca
            color: Theme.colAccent
            font.family: Ui.fuente
            font.pixelSize: Ui.s(7)
            font.bold: true
        }

        MouseArea {
            id: pointer

            anchors.fill: parent
            hoverEnabled: true
            enabled: boton.habilitado
            cursorShape: boton.habilitado ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: boton.clicked()
        }
    }

    Item {
        id: backdrop

        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: panel.closeRequested()

        // Clic fuera de la tarjeta: cerrar
        MouseArea {
            anchors.fill: parent
            onClicked: panel.closeRequested()
        }

        // Zona recortada bajo el borde inferior de la barra: la tarjeta se
        // desliza desde detrás de la barra sin asomar por encima de ella.
        Item {
            id: zonaDesplegable

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.topMargin: Ui.s(36) - Math.max(1, Ui.s(1))
            clip: true

            Rectangle {
                id: tarjeta

                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter

                width: panel.anchoTarjeta
                height: panel.altoTarjeta

                color: Theme.colBar
                radius: Ui.s(2)

                opacity: panel.open ? 1 : 0

                transform: Translate {
                    y: panel.open ? 0 : -(panel.altoTarjeta + Ui.s(24))

                    Behavior on y {
                        NumberAnimation {
                            duration: 240
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Behavior on opacity {
                    NumberAnimation { duration: 150 }
                }

                // Consumir clics dentro de la tarjeta
                MouseArea {
                    anchors.fill: parent
                }

                // Bordes laterales e inferior (sin borde superior para quedar
                // unida a la barra).
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(1, Ui.s(1))
                    color: Theme.colLine
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(1, Ui.s(1))
                    color: Theme.colLine
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: Math.max(1, Ui.s(1))
                    color: Theme.colLine
                }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Ui.s(18)
                anchors.rightMargin: Ui.s(18)
                anchors.topMargin: Ui.s(18)
                anchors.bottomMargin: Ui.s(16)
                spacing: Ui.s(18)

                // ---------------------------------------------------------
                // Portada (o marcador YoRHa si no hay carátula)
                // ---------------------------------------------------------
                Rectangle {
                    id: portada

                    Layout.preferredWidth: Ui.s(176)
                    Layout.minimumWidth: Ui.s(176)
                    Layout.maximumWidth: Ui.s(176)
                    Layout.preferredHeight: Ui.s(176)
                    Layout.minimumHeight: Ui.s(176)
                    Layout.maximumHeight: Ui.s(176)
                    Layout.alignment: Qt.AlignVCenter

                    color: Theme.colPanel
                    radius: Ui.s(1)
                    border.width: Math.max(1, Ui.s(1))
                    border.color: Theme.colSoftLine
                    clip: true

                    Image {
                        id: imagenPortada

                        anchors.fill: parent
                        source: panel.caratula
                        sourceSize.width: Ui.s(352)
                        sourceSize.height: Ui.s(352)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        smooth: true
                        visible: panel.caratula.length > 0
                            && status === Image.Ready
                    }

                    Item {
                        anchors.fill: parent
                        visible: imagenPortada.status !== Image.Ready
                            || panel.caratula.length === 0

                        Canvas {
                            anchors.fill: parent

                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()

                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)

                                // Retícula tenue de fondo
                                ctx.strokeStyle = Theme.colSoftLine
                                ctx.lineWidth = 1
                                ctx.globalAlpha = 0.45
                                var paso = width / 6
                                for (var i = 1; i < 6; ++i) {
                                    ctx.beginPath()
                                    ctx.moveTo(i * paso, 0)
                                    ctx.lineTo(i * paso, height)
                                    ctx.stroke()
                                    ctx.beginPath()
                                    ctx.moveTo(0, i * paso)
                                    ctx.lineTo(width, i * paso)
                                    ctx.stroke()
                                }
                                ctx.globalAlpha = 1

                                // Emblema geométrico central
                                var cx = width / 2
                                var cy = height * 0.46
                                var r = width * 0.20

                                ctx.strokeStyle = Theme.colAccent
                                ctx.lineWidth = Math.max(1, width * 0.009)
                                ctx.globalAlpha = 0.70
                                ctx.beginPath()
                                ctx.arc(cx, cy, r, 0, Math.PI * 2)
                                ctx.stroke()

                                ctx.globalAlpha = 0.38
                                ctx.beginPath()
                                ctx.arc(cx, cy, r * 0.62, 0, Math.PI * 2)
                                ctx.stroke()

                                ctx.beginPath()
                                ctx.moveTo(cx, cy - r * 1.5)
                                ctx.lineTo(cx, cy - r * 0.82)
                                ctx.moveTo(cx, cy + r * 0.82)
                                ctx.lineTo(cx, cy + r * 1.5)
                                ctx.moveTo(cx - r * 1.5, cy)
                                ctx.lineTo(cx - r * 0.82, cy)
                                ctx.moveTo(cx + r * 0.82, cy)
                                ctx.lineTo(cx + r * 1.5, cy)
                                ctx.stroke()

                                ctx.globalAlpha = 0.85
                                ctx.fillStyle = Theme.colAccent
                                var lado = width * 0.055
                                ctx.fillRect(cx - lado / 2, cy - lado / 2, lado, lado)
                                ctx.globalAlpha = 1
                            }
                        }

                        Text {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.topMargin: Ui.s(11)
                            anchors.leftMargin: Ui.s(11)
                            text: "YORHA // NO IMG"
                            color: Theme.colDim
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(7)
                            font.letterSpacing: Ui.f(0.9)
                        }

                        Text {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottomMargin: Ui.s(14)
                            text: "SIN CARÁTULA"
                            color: Theme.colMutedDim
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(1.4)
                        }
                    }
                }

                // ---------------------------------------------------------
                // Centro: estado, pista, progreso y controles
                // ---------------------------------------------------------
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 0
                    Layout.fillHeight: true
                    spacing: Ui.s(2)

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Ui.s(14)
                        spacing: Ui.s(7)

                        Rectangle {
                            Layout.preferredWidth: Ui.s(3)
                            Layout.preferredHeight: Ui.s(12)
                            color: panel.reproduciendo
                                ? Theme.colAccent
                                : Theme.colDim
                        }

                        Text {
                            text: panel.textoEstado
                            color: panel.reproduciendo
                                ? Theme.colText
                                : Theme.colMuted
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(9)
                            font.letterSpacing: Ui.f(1.1)
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Text {
                            text: "YORHA // ESC"
                            color: Theme.colDim
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.9)
                        }
                    }

                    // Pista activa
                    ColumnLayout {
                        visible: !!panel.jugador
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: Ui.s(2)

                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Ui.s(4)
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.maximumHeight: Ui.s(46)
                            text: panel.titulo
                            color: Theme.colBright
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(18)
                            font.letterSpacing: Ui.f(0.2)
                            lineHeight: 1.08
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: panel.artista
                            color: Theme.colMuted
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(11)
                            font.letterSpacing: Ui.f(0.4)
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }

                        Text {
                            Layout.fillWidth: true
                            text: panel.album.length > 0
                                ? panel.album
                                : "SIN ÁLBUM"
                            color: Theme.colDim
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(9)
                            font.letterSpacing: Ui.f(0.6)
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }

                        Item {
                            Layout.fillHeight: true
                            Layout.fillWidth: true
                            Layout.minimumHeight: Ui.s(4)
                        }

                        // Barra de progreso con búsqueda por clic/arrastre
                        Item {
                            id: barraProgreso

                            Layout.fillWidth: true
                            Layout.preferredHeight: Ui.s(16)

                            readonly property bool interactiva: !!panel.jugador
                                && panel.jugador.canSeek
                                && panel.jugador.positionSupported
                                && panel.duracion > 0

                            Rectangle {
                                id: pistaProgreso

                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: Ui.s(3)
                                radius: Ui.s(1)
                                color: Theme.colSoftLine
                            }

                            Rectangle {
                                anchors.verticalCenter: pistaProgreso.verticalCenter
                                width: pistaProgreso.width * panel.proporcion
                                height: pistaProgreso.height
                                radius: pistaProgreso.radius
                                color: Theme.colAccent
                            }

                            Rectangle {
                                anchors.verticalCenter: pistaProgreso.verticalCenter
                                x: Math.max(0, Math.min(pistaProgreso.width - width,
                                    pistaProgreso.width * panel.proporcion - width / 2))
                                width: Ui.s(4)
                                height: Ui.s(11)
                                radius: Ui.s(1)
                                color: barraProgreso.interactiva
                                    && barraPuntero.containsMouse
                                    ? Theme.colBright
                                    : Theme.colAccent
                                opacity: barraProgreso.interactiva ? 1 : 0.5

                                Behavior on color {
                                    ColorAnimation { duration: 100 }
                                }
                            }

                            MouseArea {
                                id: barraPuntero

                                anchors.fill: parent
                                enabled: barraProgreso.interactiva
                                hoverEnabled: true
                                cursorShape: enabled
                                    ? Qt.PointingHandCursor
                                    : Qt.ArrowCursor

                                function buscarEn(x) {
                                    var r = Math.max(0, Math.min(1, x / width))
                                    panel.buscar(panel.duracion * r)
                                }

                                onPressed: function(mouse) {
                                    buscarEn(mouse.x)
                                }

                                onPositionChanged: function(mouse) {
                                    if (pressed)
                                        buscarEn(mouse.x)
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Ui.s(8)

                            Text {
                                text: panel.formatearTiempo(panel.posicion, "0:00")
                                color: Theme.colMuted
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(9)
                                font.letterSpacing: Ui.f(0.4)
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Text {
                                text: panel.textoDuracion()
                                color: Theme.colDim
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(9)
                                font.letterSpacing: Ui.f(0.4)
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Ui.s(42)
                            Layout.topMargin: Ui.s(3)
                            Layout.alignment: Qt.AlignHCenter
                            spacing: Ui.s(10)

                            Item {
                                Layout.fillWidth: true
                            }

                            BotonControl {
                                tipo: "shuffle"
                                activo: !!panel.jugador && panel.jugador.shuffle === true
                                habilitado: panel.puedeControlar
                                    && !!panel.jugador
                                    && panel.jugador.shuffleSupported
                                onClicked: panel.alternarAleatorio()
                            }

                            BotonControl {
                                tipo: "prev"
                                habilitado: panel.puedeControlar
                                    && !!panel.jugador
                                    && panel.jugador.canGoPrevious
                                onClicked: panel.anterior()
                            }

                            BotonControl {
                                tipo: panel.reproduciendo ? "pause" : "play"
                                principal: true
                                habilitado: !!panel.jugador && panel.jugador.canControl
                                    && (panel.jugador.canTogglePlaying
                                        || (panel.reproduciendo
                                            ? panel.jugador.canPause
                                            : panel.jugador.canPlay))
                                onClicked: panel.alternarReproduccion()
                            }

                            BotonControl {
                                tipo: "next"
                                habilitado: panel.puedeControlar
                                    && !!panel.jugador
                                    && panel.jugador.canGoNext
                                onClicked: panel.siguiente()
                            }

                            BotonControl {
                                tipo: "repeat"
                                activo: !!panel.jugador
                                    && Number(panel.jugador.loopState) !== 0
                                marca: !!panel.jugador
                                    ? (Number(panel.jugador.loopState) === 1
                                        ? "1"
                                        : (Number(panel.jugador.loopState) === 2
                                            ? "∞"
                                            : ""))
                                    : ""
                                habilitado: panel.puedeControlar
                                    && !!panel.jugador
                                    && panel.jugador.loopSupported
                                onClicked: panel.ciclarBucle()
                            }

                            Item {
                                Layout.fillWidth: true
                            }
                        }
                    }

                    // Estado vacío sin reproductor
                    Item {
                        visible: !panel.jugador
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: Ui.s(7)

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "SIN REPRODUCTOR ACTIVO"
                                color: Theme.colText
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(12)
                                font.letterSpacing: Ui.f(1.4)
                            }

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: Ui.s(48)
                                Layout.preferredHeight: Math.max(1, Ui.s(1))
                                color: Theme.colLine
                                opacity: 0.6
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "ABRE MÚSICA O VÍDEO PARA CONTROLARLO AQUÍ"
                                color: Theme.colDim
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(8)
                                font.letterSpacing: Ui.f(0.8)
                            }
                        }
                    }
                }

                // Separador vertical
                Rectangle {
                    Layout.preferredWidth: Math.max(1, Ui.s(1))
                    Layout.minimumWidth: Math.max(1, Ui.s(1))
                    Layout.maximumWidth: Math.max(1, Ui.s(1))
                    Layout.fillHeight: true
                    color: Theme.colLine
                    opacity: 0.35
                }

                // ---------------------------------------------------------
                // Derecha: lista de reproductores MPRIS
                // ---------------------------------------------------------
                ColumnLayout {
                    Layout.preferredWidth: Ui.s(204)
                    Layout.minimumWidth: Ui.s(204)
                    Layout.maximumWidth: Ui.s(204)
                    Layout.fillHeight: true
                    spacing: Ui.s(8)

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Ui.s(14)
                        spacing: Ui.s(7)

                        Rectangle {
                            Layout.preferredWidth: Ui.s(3)
                            Layout.preferredHeight: Ui.s(12)
                            color: Theme.colAccent
                        }

                        Text {
                            text: "REPRODUCTORES"
                            color: Theme.colText
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(9)
                            font.letterSpacing: Ui.f(1.0)
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Text {
                            text: panel.dosDigitos(panel.jugadores.length)
                            color: Theme.colDim
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.8)
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.max(1, Ui.s(1))
                        color: Theme.colLine
                        opacity: 0.45
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ListView {
                            id: listaJugadores

                            anchors.fill: parent
                            clip: true
                            spacing: Ui.s(4)
                            model: panel.jugadores
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: contentHeight > height

                            delegate: Rectangle {
                                id: filaJugador

                                required property var modelData
                                required property int index

                                readonly property bool activo: panel.esJugadorActivo(modelData)

                                width: listaJugadores.width
                                height: Ui.s(42)
                                radius: Ui.s(1)

                                color: activo
                                    ? Theme.colActiveBg
                                    : (filaPointer.containsMouse
                                        ? Theme.colHoverSoft
                                        : "transparent")
                                border.width: Math.max(1, Ui.s(1))
                                border.color: activo
                                    ? Theme.colAccent
                                    : (filaPointer.containsMouse
                                        ? Theme.colSoftLine
                                        : "transparent")

                                Behavior on color {
                                    ColorAnimation { duration: 100 }
                                }
                                Behavior on border.color {
                                    ColorAnimation { duration: 100 }
                                }

                                Rectangle {
                                    visible: filaJugador.activo
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: Ui.s(2)
                                    color: Theme.colAccent
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Ui.s(10)
                                    anchors.rightMargin: Ui.s(8)
                                    anchors.topMargin: Ui.s(5)
                                    anchors.bottomMargin: Ui.s(4)
                                    spacing: Ui.s(1)

                                    Text {
                                        Layout.fillWidth: true
                                        text: {
                                            var t = Ui.unaLinea(filaJugador.modelData.trackTitle || "")
                                            return t.length > 0 ? t : "SIN TÍTULO"
                                        }
                                        color: filaJugador.activo
                                            ? Theme.colText
                                            : Theme.colMuted
                                        font.family: Ui.fuente
                                        font.pixelSize: Ui.s(9)
                                        font.letterSpacing: Ui.f(0.3)
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: {
                                            var j = filaJugador.modelData
                                            var nombre = String(j.identity || j.desktopEntry || "")
                                                .trim().toUpperCase()
                                            if (nombre.length === 0)
                                                nombre = "MPRIS"
                                            return nombre + " // " + panel.estadoCortoDe(j)
                                        }
                                        color: filaJugador.modelData.isPlaying
                                            ? Theme.colAccent
                                            : Theme.colDim
                                        font.family: Ui.fuente
                                        font.pixelSize: Ui.s(7)
                                        font.letterSpacing: Ui.f(0.6)
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                }

                                MouseArea {
                                    id: filaPointer

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: panel.seleccionarJugador(filaJugador.modelData)
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: panel.jugadores.length === 0
                            text: "SIN REPRODUCTORES"
                            color: Theme.colDim
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.8)
                        }
                    }
                }
            }
            }
        }
    }
}
