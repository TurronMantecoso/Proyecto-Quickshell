//pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import "../components"

// Panel de diagnóstico del sistema, estilo YoRHa.
// Muestra CPU, RAM, temperaturas, almacenamiento y actividad de red.
// Solo sondea mientras está visible. El porcentaje de CPU se recibe
// desde Cpu.qml para no duplicar la lectura de /proc/stat.
PanelWindow {
    id: dashboard

    property bool open: false
    property bool cerrando: false
    property real cpuPorcentaje: 0
    property int nucleos: 0

    property real memoriaUsadaGb: 0
    property real memoriaTotalGb: 0
    property real memoriaPorcentaje: 0

    property real tiempoActivoSeg: 0
    property real carga1: 0
    property real carga5: 0
    property real carga15: 0

    property real tempCpu: -1
    property real tempNvme: -1
    property real tempWifi: -1

    property var discos: []

    property string interfazRed: ""
    property real redRx: 0
    property real redTx: 0

    property var cpuHistorial: []
    property var ramHistorial: []
    property var redRxHistorial: []
    property var redTxHistorial: []

    property real rxAnterior: -1
    property real txAnterior: -1
    property real tiempoAnterior: 0

    // Iconos de aplicaciones que siguen ejecutándose en segundo plano
    readonly property var bandeja: SystemTray.items.values

    readonly property bool redEsWifi: /^(wl|wlan|wlp)/.test(interfazRed)
    readonly property string iconoRed: interfazRed.length === 0
        ? "wifi-off.svg"
        : redEsWifi
            ? "wifi.svg"
            : "ethernet-port.svg"

    signal closeRequested()

    // Paleta YoRHa (misma que AppLauncher)
    readonly property color colBackground: "#1C1C1A"
    readonly property color colPanel: "#20201E"
    readonly property color colLine: "#5A554D"
    readonly property color colSoftLine: "#3A3833"
    readonly property color colMuted: "#A49B8C"
    readonly property color colText: "#C8B99F"
    readonly property color colAccent: "#A58B65"
    readonly property color colDim: "#6E6A62"
    readonly property color colTrack: "#3A3833"
    readonly property color colWarning: "#A65F42"
    readonly property color colGuide: "#2E2C28"

    visible: open || cerrando
    color: "transparent"

    onOpenChanged: {
        if (open) {
            cerrarTimer.stop()
            cerrando = false
            cpuHistorial = []
            ramHistorial = []
            redRxHistorial = []
            redTxHistorial = []
            redRx = 0
            redTx = 0
            rxAnterior = -1
            txAnterior = -1
            tiempoAnterior = 0
        } else if (!cerrando) {
            cerrando = true
            cerrarTimer.restart()
        }
    }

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
    WlrLayershell.namespace: "quickshell-dashboard"
    WlrLayershell.keyboardFocus: open
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    function dosDigitos(n) {
        return n < 10 ? "0" + n : String(n)
    }

    function formatearUptime(segundos) {
        var s = Math.max(0, Math.floor(segundos))
        var dias = Math.floor(s / 86400)
        s -= dias * 86400
        var horas = Math.floor(s / 3600)
        s -= horas * 3600
        var minutos = Math.floor(s / 60)
        s -= minutos * 60
        var reloj = dosDigitos(horas) + ":" + dosDigitos(minutos) + ":" + dosDigitos(s)
        return dias > 0 ? dias + "D " + reloj : reloj
    }

    function formatearVelocidad(bytesPorSeg) {
        var v = Number(bytesPorSeg) || 0
        if (!isFinite(v) || v < 0)
            v = 0

        var unidades = ["B/s", "KB/s", "MB/s", "GB/s"]
        var i = 0
        while (v >= 1024 && i < unidades.length - 1) {
            v /= 1024
            i++
        }

        var texto
        if (i === 0)
            texto = String(Math.round(v))
        else if (v >= 100)
            texto = v.toFixed(0)
        else if (v >= 10)
            texto = v.toFixed(1)
        else
            texto = v.toFixed(2)

        return texto + " " + unidades[i]
    }

    function agregarMuestra(historial, valor, maximo) {
        var nuevo = historial ? historial.slice() : []
        if (nuevo.length >= maximo)
            nuevo = nuevo.slice(nuevo.length - maximo + 1)
        nuevo.push(valor)
        return nuevo
    }

    function actualizar(texto) {
        if (!texto)
            return

        var seccion = ""
        var lineas = texto.split("\n")

        var totalKb = 0
        var disponibleKb = 0

        var discosNuevos = []

        var tempCpuPaquete = -1
        var tempCpuNucleoMax = -1
        var tempCpuRespaldo = -1
        var tempNvmeNueva = -1
        var tempWifiNueva = -1

        var ifaceElegida = ""
        var ifaceElegidaVirtual = true

        var hayNet = false
        var rxEncontrado = 0
        var txEncontrado = 0

        for (var i = 0; i < lineas.length; i++) {
            var linea = lineas[i].trim()
            if (linea.length === 0)
                continue

            if (linea.indexOf("@@") === 0) {
                if (linea === "@@MEM@@")
                    seccion = "mem"
                else if (linea === "@@DF@@")
                    seccion = "df"
                else if (linea === "@@TEMP@@")
                    seccion = "temp"
                else if (linea === "@@ROUTE@@")
                    seccion = "route"
                else if (linea === "@@NET@@")
                    seccion = "net"
                continue
            }

            if (seccion === "mem") {
                if (linea.indexOf("MemTotal:") === 0) {
                    totalKb = Number(linea.split(/\s+/)[1]) || 0
                } else if (linea.indexOf("MemAvailable:") === 0) {
                    disponibleKb = Number(linea.split(/\s+/)[1]) || 0
                } else {
                    var partes = linea.split(/\s+/)

                    // /proc/uptime: "12345.67 8901.23"
                    if (partes.length === 2
                            && !isNaN(Number(partes[0]))
                            && !isNaN(Number(partes[1]))) {
                        tiempoActivoSeg = Number(partes[0])
                    } else if (partes.length >= 5 && partes[3].indexOf("/") !== -1) {
                        // /proc/loadavg: "0.45 0.32 0.25 1/1234 5678"
                        carga1 = Number(partes[0]) || 0
                        carga5 = Number(partes[1]) || 0
                        carga15 = Number(partes[2]) || 0
                    }
                }
            } else if (seccion === "df") {
                var camposDf = linea.split(/\s+/)
                if (camposDf.length < 6)
                    continue

                var destino = camposDf[1]
                if (destino !== "/" && destino !== "/boot")
                    continue

                var totalBytes = Number(camposDf[2]) || 0
                var usadoBytes = Number(camposDf[3]) || 0
                if (totalBytes <= 0)
                    continue

                discosNuevos.push({
                    nombre: destino === "/" ? "RAÍZ /" : "/BOOT",
                    orden: destino === "/" ? 0 : 1,
                    usadoGb: usadoBytes / 1073741824,
                    totalGb: totalBytes / 1073741824,
                    porcentaje: Math.max(0, Math.min(100, usadoBytes / totalBytes * 100))
                })
            } else if (seccion === "temp") {
                if (linea.indexOf("TEMP|") !== 0)
                    continue

                var camposTemp = linea.split("|")
                if (camposTemp.length < 5)
                    continue

                var chip = camposTemp[1]
                var archivo = camposTemp[2]
                var etiqueta = camposTemp[3]
                var crudo = Number(camposTemp[4])
                if (!isFinite(crudo))
                    continue

                var temp = crudo / 1000
                if (temp <= -50 || temp > 200)
                    continue

                if (chip.indexOf("coretemp") !== -1) {
                    if (etiqueta.indexOf("Package") !== -1)
                        tempCpuPaquete = temp
                    else if (etiqueta.indexOf("Core") !== -1)
                        tempCpuNucleoMax = Math.max(tempCpuNucleoMax, temp)
                    else if (etiqueta.indexOf("CPU") !== -1)
                        tempCpuRespaldo = Math.max(tempCpuRespaldo, temp)
                } else if (chip.indexOf("nvme") !== -1) {
                    if (archivo === "temp1_input"
                            || etiqueta.toLowerCase().indexOf("composite") !== -1)
                        tempNvmeNueva = temp
                    else if (tempNvmeNueva < 0)
                        tempNvmeNueva = temp
                } else if (chip.indexOf("iwlwifi") !== -1
                        || chip.indexOf("wifi") !== -1) {
                    if (tempWifiNueva < 0 || temp > tempWifiNueva)
                        tempWifiNueva = temp
                } else if ((chip.indexOf("thinkpad") !== -1
                        || chip.indexOf("acpitz") !== -1)
                        && etiqueta.indexOf("CPU") !== -1) {
                    tempCpuRespaldo = Math.max(tempCpuRespaldo, temp)
                }
            } else if (seccion === "route") {
                if (linea.indexOf("Iface") === 0)
                    continue

                var camposRuta = linea.split(/\s+/)
                if (camposRuta.length >= 8
                        && camposRuta[1] === "00000000"
                        && camposRuta[7] === "00000000") {
                    var nombreRuta = camposRuta[0]
                    var esVirtual = /^(lo|tun|wg|tailscale|docker|virbr|br-)/.test(nombreRuta)

                    if (ifaceElegida.length === 0
                            || (!esVirtual && ifaceElegidaVirtual)) {
                        ifaceElegida = nombreRuta
                        ifaceElegidaVirtual = esVirtual
                    }
                }
            } else if (seccion === "net") {
                var dosPuntos = linea.indexOf(":")
                if (dosPuntos <= 0)
                    continue

                var nombreIf = linea.slice(0, dosPuntos).trim()
                if (nombreIf !== ifaceElegida)
                    continue

                var camposNet = linea.slice(dosPuntos + 1).trim().split(/\s+/)
                if (camposNet.length >= 10) {
                    rxEncontrado = Number(camposNet[0]) || 0
                    txEncontrado = Number(camposNet[8]) || 0
                    hayNet = true
                }
            }
        }

        if (totalKb > 0) {
            var usadaKb = Math.max(0, totalKb - disponibleKb)
            memoriaTotalGb = totalKb / 1048576
            memoriaUsadaGb = usadaKb / 1048576
            memoriaPorcentaje = Math.max(
                0,
                Math.min(100, usadaKb / totalKb * 100)
            )
        }

        if (discosNuevos.length > 0) {
            discosNuevos.sort(function(a, b) {
                return a.orden - b.orden
            })
            discos = discosNuevos
        }

        tempCpu = tempCpuPaquete >= 0
            ? tempCpuPaquete
            : (tempCpuNucleoMax >= 0 ? tempCpuNucleoMax : tempCpuRespaldo)
        tempNvme = tempNvmeNueva
        tempWifi = tempWifiNueva

        if (hayNet) {
            var ahora = Date.now()
            var dt = tiempoAnterior > 0 ? (ahora - tiempoAnterior) / 1000 : 0

            if (interfazRed === ifaceElegida
                    && dt > 0
                    && rxAnterior >= 0
                    && txAnterior >= 0
                    && rxEncontrado >= rxAnterior
                    && txEncontrado >= txAnterior) {
                redRx = (rxEncontrado - rxAnterior) / dt
                redTx = (txEncontrado - txAnterior) / dt
            } else if (interfazRed !== ifaceElegida
                    || rxEncontrado < rxAnterior
                    || txEncontrado < txAnterior) {
                redRx = 0
                redTx = 0
            }

            interfazRed = ifaceElegida
            rxAnterior = rxEncontrado
            txAnterior = txEncontrado
            tiempoAnterior = ahora
        } else {
            interfazRed = ifaceElegida.length > 0 ? ifaceElegida : ""
            redRx = 0
            redTx = 0
            rxAnterior = -1
            txAnterior = -1
            tiempoAnterior = 0
        }

        cpuHistorial = agregarMuestra(
            cpuHistorial,
            Math.max(0, Math.min(100, cpuPorcentaje)),
            32
        )
        ramHistorial = agregarMuestra(
            ramHistorial,
            Math.max(0, Math.min(100, memoriaPorcentaje)),
            32
        )
        redRxHistorial = agregarMuestra(redRxHistorial, Math.max(0, redRx), 32)
        redTxHistorial = agregarMuestra(redTxHistorial, Math.max(0, redTx), 32)
    }

    // Barra segmentada estilo YoRHa
    component BarraSegmentada: Row {
        id: barra

        property real valor: 0
        property color colorLleno: "#A58B65"
        property color colorVacio: "#3A3833"
        property int segmentos: 20

        spacing: Ui.s(2)
        height: Ui.s(6)

        Repeater {
            model: barra.segmentos

            Rectangle {
                required property int index

                width: Math.max(
                    1,
                    (barra.width - barra.spacing * (barra.segmentos - 1))
                        / barra.segmentos
                )
                height: barra.height

                color: index < Math.round(barra.valor * barra.segmentos)
                    ? barra.colorLleno
                    : barra.colorVacio

                Behavior on color {
                    ColorAnimation { duration: 140 }
                }
            }
        }
    }

    // Tarjeta de métrica con barra y sparkline (CPU / RAM)
    component TarjetaMetrica: Rectangle {
        id: tarjeta

        property string etiqueta: ""
        property string icono: ""
        property real porcentaje: 0
        property string detalle: ""
        property var historial: []

        readonly property bool alerta: porcentaje >= 85

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: Ui.s(106)

        color: dashboard.colPanel
        radius: Ui.s(2)
        border.width: Math.max(1, Ui.s(1))
        border.color: dashboard.colSoftLine

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Ui.s(10)
            spacing: Ui.s(6)

            RowLayout {
                Layout.fillWidth: true
                spacing: Ui.s(6)

                Image {
                    source: Qt.resolvedUrl("../assets/icons/" + tarjeta.icono)
                    sourceSize.width: Ui.s(13)
                    sourceSize.height: Ui.s(13)
                    Layout.preferredWidth: Ui.s(13)
                    Layout.preferredHeight: Ui.s(13)
                    fillMode: Image.PreserveAspectFit
                }

                Text {
                    text: tarjeta.etiqueta
                    color: dashboard.colMuted
                    font.family: "monospace"
                    font.pixelSize: Ui.s(9)
                    font.letterSpacing: Ui.f(1.0)
                }

                Item {
                    Layout.fillWidth: true
                }

                Text {
                    text: Math.round(tarjeta.porcentaje) + "%"
                    color: tarjeta.alerta
                        ? dashboard.colWarning
                        : dashboard.colText
                    font.family: "monospace"
                    font.pixelSize: Ui.s(18)
                }
            }

            BarraSegmentada {
                Layout.fillWidth: true
                Layout.preferredHeight: Ui.s(5)

                valor: Math.max(0, Math.min(1, tarjeta.porcentaje / 100))
                colorLleno: tarjeta.alerta
                    ? dashboard.colWarning
                    : dashboard.colAccent
                colorVacio: dashboard.colTrack
                segmentos: 20
            }

            Sparkline {
                Layout.fillWidth: true
                Layout.preferredHeight: Ui.s(24)

                series: [{
                    valores: tarjeta.historial,
                    color: tarjeta.alerta
                        ? dashboard.colWarning
                        : dashboard.colAccent
                }]
                valorMaximo: 100
                colorGuia: dashboard.colGuide
            }

            Text {
                Layout.fillWidth: true
                text: tarjeta.detalle
                color: dashboard.colDim
                font.family: "monospace"
                font.pixelSize: Ui.s(9)
                font.letterSpacing: Ui.f(0.5)
                elide: Text.ElideRight
            }
        }
    }

    // Celda de temperatura
    component CeldaTemperatura: Rectangle {
        id: celda

        property string etiqueta: ""
        property real temperatura: -1
        property real limite: 85

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: Ui.s(50)

        color: dashboard.colPanel
        radius: Ui.s(2)
        border.width: Math.max(1, Ui.s(1))
        border.color: dashboard.colSoftLine

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: Ui.s(10)
            anchors.rightMargin: Ui.s(10)
            anchors.topMargin: Ui.s(7)
            anchors.bottomMargin: Ui.s(7)
            spacing: Ui.s(2)

            Text {
                text: celda.etiqueta
                color: dashboard.colDim
                font.family: "monospace"
                font.pixelSize: Ui.s(8)
                font.letterSpacing: Ui.f(0.8)
            }

            Text {
                text: celda.temperatura < 0
                    ? "—"
                    : Math.round(celda.temperatura) + "°C"
                color: celda.temperatura >= celda.limite
                    ? dashboard.colWarning
                    : dashboard.colText
                font.family: "monospace"
                font.pixelSize: Ui.s(16)
            }
        }
    }

    Timer {
        interval: 1500
        running: dashboard.open
        repeat: true
        triggeredOnStart: true

        onTriggered: statsProc.running = true
    }

    Process {
        id: statsProc

        command: ["sh", "-c", [
            "echo @@MEM@@",
            "cat /proc/meminfo /proc/uptime /proc/loadavg",
            "echo @@DF@@",
            "df -B1 --output=source,target,size,used,avail,pcent / /boot 2>/dev/null",
            "echo @@TEMP@@",
            "for h in /sys/class/hwmon/hwmon*; do",
            "  n=$(cat \"$h/name\" 2>/dev/null)",
            "  for f in \"$h\"/temp*_input; do",
            "    [ -r \"$f\" ] || continue",
            "    b=${f%_input}",
            "    l=\"\"",
            "    [ -r \"${b}_label\" ] && l=$(cat \"${b}_label\")",
            "    echo \"TEMP|$n|${f##*/}|$l|$(cat \"$f\" 2>/dev/null)\"",
            "  done",
            "done",
            "echo @@ROUTE@@",
            "cat /proc/net/route",
            "echo @@NET@@",
            "cat /proc/net/dev"
        ].join("\n")]

        stdout: StdioCollector {
            id: statsCollector

            onStreamFinished: dashboard.actualizar(statsCollector.text)
        }
    }

    Timer {
        id: cerrarTimer

        interval: 210
        repeat: false

        onTriggered: dashboard.cerrando = false
    }

    Item {
        id: backdrop

        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: dashboard.closeRequested()

        // Clic fuera del panel: cerrar
        MouseArea {
            anchors.fill: parent
            onClicked: dashboard.closeRequested()
        }

        Rectangle {
            id: card

            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: Ui.s(46)
            anchors.rightMargin: Ui.s(12)

            width: Math.min(Ui.s(410), parent.width - Ui.s(24))
            height: contenido.implicitHeight + Ui.s(32)

            color: dashboard.colBackground
            radius: Ui.s(2)
            border.width: Math.max(1, Ui.s(1))
            border.color: dashboard.colLine

            opacity: dashboard.open ? 1 : 0
            scale: dashboard.open ? 1 : 0.97
            transformOrigin: Item.TopRight

            transform: Translate {
                y: dashboard.open ? 0 : -Ui.s(12)

                Behavior on y {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: 140
                }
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

                width: Ui.s(64)
                height: Math.max(1, Ui.s(2))

                color: dashboard.colAccent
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
                        color: dashboard.colAccent
                    }

                    Text {
                        text: "SISTEMA // DIAGNÓSTICO"
                        color: dashboard.colText
                        font.family: "monospace"
                        font.pixelSize: Ui.s(11)
                        font.letterSpacing: Ui.f(1.0)
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "YORHA // ESC"
                        color: dashboard.colDim
                        font.family: "monospace"
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(1.0)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Ui.s(1))
                    color: dashboard.colLine
                    opacity: 0.6
                }

                // CPU y RAM
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(8)

                    TarjetaMetrica {
                        etiqueta: "CPU"
                        icono: "cpu.svg"
                        porcentaje: dashboard.cpuPorcentaje
                        historial: dashboard.cpuHistorial
                        detalle: dashboard.nucleos + " NÚCLEOS"
                    }

                    TarjetaMetrica {
                        etiqueta: "MEMORIA"
                        icono: "memory-stick.svg"
                        porcentaje: dashboard.memoriaPorcentaje
                        historial: dashboard.ramHistorial
                        detalle: dashboard.memoriaTotalGb > 0
                            ? dashboard.memoriaUsadaGb.toFixed(1) + " / "
                                + dashboard.memoriaTotalGb.toFixed(1) + " GB"
                            : "—"
                    }
                }

                // Temperaturas
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(6)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Ui.s(6)

                        Rectangle {
                            Layout.preferredWidth: Ui.s(3)
                            Layout.preferredHeight: Ui.s(10)
                            color: dashboard.colAccent
                        }

                        Text {
                            text: "TEMPERATURAS"
                            color: dashboard.colMuted
                            font.family: "monospace"
                            font.pixelSize: Ui.s(9)
                            font.letterSpacing: Ui.f(1.0)
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Ui.s(8)

                        CeldaTemperatura {
                            etiqueta: "CPU"
                            temperatura: dashboard.tempCpu
                            limite: 85
                        }

                        CeldaTemperatura {
                            etiqueta: "NVME"
                            temperatura: dashboard.tempNvme
                            limite: 70
                        }

                        CeldaTemperatura {
                            etiqueta: "WIFI"
                            temperatura: dashboard.tempWifi
                            limite: 70
                        }
                    }
                }

                // Almacenamiento
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(6)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Ui.s(6)

                        Rectangle {
                            Layout.preferredWidth: Ui.s(3)
                            Layout.preferredHeight: Ui.s(10)
                            color: dashboard.colAccent
                        }

                        Text {
                            text: "ALMACENAMIENTO"
                            color: dashboard.colMuted
                            font.family: "monospace"
                            font.pixelSize: Ui.s(9)
                            font.letterSpacing: Ui.f(1.0)
                        }
                    }

                    Column {
                        Layout.fillWidth: true
                        spacing: Ui.s(5)

                        Repeater {
                            model: dashboard.discos

                            delegate: RowLayout {
                                required property var modelData

                                width: parent.width
                                spacing: Ui.s(8)

                                Text {
                                    Layout.preferredWidth: Ui.s(58)
                                    text: modelData.nombre
                                    color: dashboard.colMuted
                                    font.family: "monospace"
                                    font.pixelSize: Ui.s(9)
                                    font.letterSpacing: Ui.f(0.5)
                                }

                                BarraSegmentada {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Ui.s(5)

                                    valor: Math.max(0, Math.min(1, modelData.porcentaje / 100))
                                    colorLleno: modelData.porcentaje >= 85
                                        ? dashboard.colWarning
                                        : dashboard.colAccent
                                    colorVacio: dashboard.colTrack
                                    segmentos: 18
                                }

                                Text {
                                    Layout.preferredWidth: Ui.s(32)
                                    horizontalAlignment: Text.AlignRight
                                    text: Math.round(modelData.porcentaje) + "%"
                                    color: modelData.porcentaje >= 85
                                        ? dashboard.colWarning
                                        : dashboard.colText
                                    font.family: "monospace"
                                    font.pixelSize: Ui.s(10)
                                }

                                Text {
                                    Layout.preferredWidth: Ui.s(104)
                                    horizontalAlignment: Text.AlignRight
                                    text: modelData.usadoGb.toFixed(1) + " / "
                                        + modelData.totalGb.toFixed(1) + " GB"
                                    color: dashboard.colDim
                                    font.family: "monospace"
                                    font.pixelSize: Ui.s(9)
                                }
                            }
                        }
                    }
                }

                // Actividad de red
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Ui.s(82)

                    color: dashboard.colPanel
                    radius: Ui.s(2)
                    border.width: Math.max(1, Ui.s(1))
                    border.color: dashboard.colSoftLine

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Ui.s(10)
                        spacing: Ui.s(6)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Ui.s(6)

                            Image {
                                source: Qt.resolvedUrl("../assets/icons/" + dashboard.iconoRed)
                                sourceSize.width: Ui.s(13)
                                sourceSize.height: Ui.s(13)
                                Layout.preferredWidth: Ui.s(13)
                                Layout.preferredHeight: Ui.s(13)
                                fillMode: Image.PreserveAspectFit
                            }

                            Text {
                                text: "RED" + (dashboard.interfazRed.length > 0
                                    ? " · " + dashboard.interfazRed.toUpperCase()
                                    : " · SIN CONEXIÓN")
                                color: dashboard.colMuted
                                font.family: "monospace"
                                font.pixelSize: Ui.s(9)
                                font.letterSpacing: Ui.f(1.0)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Row {
                                spacing: Ui.s(4)

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Ui.s(5)
                                    height: Ui.s(5)
                                    color: dashboard.colAccent
                                }

                                Text {
                                    text: "RX " + dashboard.formatearVelocidad(dashboard.redRx)
                                    color: dashboard.colText
                                    font.family: "monospace"
                                    font.pixelSize: Ui.s(9)
                                }
                            }

                            Row {
                                spacing: Ui.s(4)

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Ui.s(5)
                                    height: Ui.s(5)
                                    color: dashboard.colMuted
                                }

                                Text {
                                    text: "TX " + dashboard.formatearVelocidad(dashboard.redTx)
                                    color: dashboard.colMuted
                                    font.family: "monospace"
                                    font.pixelSize: Ui.s(9)
                                }
                            }
                        }

                        Sparkline {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Ui.s(34)

                            series: [
                                {
                                    valores: dashboard.redRxHistorial,
                                    color: dashboard.colAccent
                                },
                                {
                                    valores: dashboard.redTxHistorial,
                                    color: dashboard.colMuted
                                }
                            ]
                            colorGuia: dashboard.colGuide
                        }
                    }
                }

                // Aplicaciones en segundo plano (bandeja del sistema)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(6)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Ui.s(6)

                        Rectangle {
                            Layout.preferredWidth: Ui.s(3)
                            Layout.preferredHeight: Ui.s(10)
                            color: dashboard.colAccent
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "APLICACIONES EN SEGUNDO PLANO"
                            color: dashboard.colMuted
                            font.family: "monospace"
                            font.pixelSize: Ui.s(9)
                            font.letterSpacing: Ui.f(1.0)
                        }

                        Text {
                            text: dashboard.bandeja.length > 0
                                ? dashboard.bandeja.length + " ACTIVAS"
                                : "NINGUNA"
                            color: dashboard.colDim
                            font.family: "monospace"
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.6)
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: Ui.s(6)

                        Repeater {
                            model: dashboard.bandeja

                            delegate: Rectangle {
                                id: celdaBandeja

                                required property var modelData

                                readonly property string titulo: modelData.tooltipTitle
                                    || modelData.title
                                    || modelData.id
                                    || "APLICACIÓN"

                                width: Ui.s(34)
                                height: Ui.s(34)

                                color: pointerBandeja.containsMouse
                                    || menuBandeja.visible
                                    ? "#2E2C28"
                                    : dashboard.colPanel
                                radius: Ui.s(2)
                                border.width: Math.max(1, Ui.s(1))
                                border.color: pointerBandeja.containsMouse
                                    || menuBandeja.visible
                                    ? dashboard.colAccent
                                    : dashboard.colSoftLine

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

                                    menuHandle: celdaBandeja.modelData.menu
                                    ancla: iconoBandeja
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
                                    anchor.edges: Edges.Top | Edges.Right
                                    anchor.gravity: Edges.Top | Edges.Left
                                    anchor.margins.bottom: Ui.s(4)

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

                                        color: "#1C1C1A"
                                        border.width: Math.max(1, Ui.s(1))
                                        border.color: "#5A554D"
                                        radius: Ui.s(1)

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.top: parent.top
                                            anchors.bottom: parent.bottom
                                            width: Ui.s(2)
                                            color: "#A58B65"
                                        }

                                        Column {
                                            id: tipColumna

                                            anchors.centerIn: parent
                                            anchors.horizontalCenterOffset: Ui.s(1)
                                            spacing: Ui.s(2)

                                            Text {
                                                text: celdaBandeja.titulo
                                                color: "#C8B99F"
                                                font.family: "monospace"
                                                font.pixelSize: Ui.s(9)
                                                font.letterSpacing: Ui.f(0.4)
                                            }

                                            Text {
                                                visible: text.length > 0
                                                text: celdaBandeja.modelData.tooltipDescription
                                                    || celdaBandeja.modelData.title
                                                    || ""
                                                color: "#A49B8C"
                                                font.family: "monospace"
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
                                        if (pointerBandeja.containsMouse && !menuBandeja.visible)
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

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Ui.s(40)
                        visible: dashboard.bandeja.length === 0

                        color: dashboard.colPanel
                        radius: Ui.s(2)
                        border.width: Math.max(1, Ui.s(1))
                        border.color: dashboard.colSoftLine

                        Text {
                            anchors.centerIn: parent
                            text: "SIN APLICACIONES EN SEGUNDO PLANO"
                            color: dashboard.colDim
                            font.family: "monospace"
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.8)
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Ui.s(1))
                    color: dashboard.colLine
                    opacity: 0.45
                }

                // Pie: tiempo activo y carga media
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(6)

                    Image {
                        source: Qt.resolvedUrl("../assets/icons/monitor-activity.svg")
                        sourceSize.width: Ui.s(12)
                        sourceSize.height: Ui.s(12)
                        Layout.preferredWidth: Ui.s(12)
                        Layout.preferredHeight: Ui.s(12)
                        fillMode: Image.PreserveAspectFit
                    }

                    Text {
                        text: "ACTIVO " + dashboard.formatearUptime(dashboard.tiempoActivoSeg)
                        color: dashboard.colMuted
                        font.family: "monospace"
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(0.5)
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "CARGA " + dashboard.carga1.toFixed(2)
                            + " " + dashboard.carga5.toFixed(2)
                            + " " + dashboard.carga15.toFixed(2)
                        color: dashboard.colDim
                        font.family: "monospace"
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(0.5)
                    }
                }
            }
        }
    }
}
