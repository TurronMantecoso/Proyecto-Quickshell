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
    property real tempGpu: -1
    property real tempWifi: -1
    property var sensoresTemp: [
        { etiqueta: "CPU", temperatura: -1, limite: 85, chip: "SIN SENSOR" },
        { etiqueta: "GPU", temperatura: -1, limite: 85, chip: "SIN SENSOR" },
        { etiqueta: "NVME", temperatura: -1, limite: 70, chip: "SIN SENSOR" },
        { etiqueta: "WIFI", temperatura: -1, limite: 70, chip: "SIN SENSOR" }
    ]

    property var discos: []

    property var interfacesRed: []
    property string interfazSeleccionada: ""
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

    readonly property bool redEsWifi: {
        for (var i = 0; i < interfacesRed.length; i++) {
            if (interfacesRed[i].nombre === interfazRed)
                return interfacesRed[i].tipo === "wifi"
        }
        return false
    }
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

    function normalizarTexto(s) {
        return String(s || "").toLowerCase()
    }

    function esChipGpu(chip) {
        return chip.indexOf("amdgpu") !== -1
            || chip.indexOf("radeon") !== -1
            || chip.indexOf("nouveau") !== -1
            || chip.indexOf("i915") !== -1
            || chip === "xe"
            || chip.indexOf("gpu") !== -1
    }

    function elegirTempCpu(sensores) {
        var mejor = null
        var mejorPuntaje = -1

        for (var i = 0; i < sensores.length; i++) {
            var s = sensores[i]
            var chip = s.chipNorm
            var etiqueta = s.etiquetaNorm
            var base = -1

            if (chip.indexOf("coretemp") !== -1)
                base = 100
            else if (chip.indexOf("k10temp") !== -1
                    || chip.indexOf("zenpower") !== -1)
                base = 95
            else if (chip.indexOf("cpu_thermal") !== -1
                    || chip.indexOf("cpu-thermal") !== -1)
                base = 90
            else if (chip.indexOf("x86_pkg_temp") !== -1)
                base = 88
            else if (chip.indexOf("soc_thermal") !== -1
                    || chip.indexOf("soc-thermal") !== -1)
                base = 85
            else if (chip === "tcpu"
                    || (s.origen === "thermal" && chip.indexOf("cpu") !== -1))
                base = 80
            else if (s.origen === "thermal"
                    && (chip.indexOf("pkg") !== -1
                        || etiqueta.indexOf("cpu") !== -1))
                base = 70
            else if ((chip.indexOf("acpitz") !== -1
                    || chip.indexOf("thinkpad") !== -1)
                    && (etiqueta.indexOf("cpu") !== -1
                        || chip.indexOf("cpu") !== -1))
                base = 40
            else if ((etiqueta.indexOf("cpu") !== -1
                    || etiqueta.indexOf("package") !== -1)
                    && (chip.indexOf("cpu") !== -1
                        || chip.indexOf("soc") !== -1))
                base = 40

            if (base < 0)
                continue

            var puntaje = base
            if (etiqueta.indexOf("package") !== -1)
                puntaje += 3
            else if (etiqueta.indexOf("tctl") !== -1
                    || etiqueta.indexOf("tdie") !== -1)
                puntaje += 2.5
            else if (etiqueta.indexOf("cpu") !== -1)
                puntaje += 2
            else if (etiqueta.indexOf("core") !== -1)
                puntaje += 1

            if (puntaje > mejorPuntaje
                    || (puntaje === mejorPuntaje
                        && mejor && s.valor > mejor.valor)) {
                mejor = s
                mejorPuntaje = puntaje
            }
        }

        return mejor
    }

    function elegirTempGpu(sensores) {
        var preferidos = []
        var resto = []

        for (var i = 0; i < sensores.length; i++) {
            var s = sensores[i]
            if (!esChipGpu(s.chipNorm))
                continue

            var etiqueta = s.etiquetaNorm
            if (etiqueta.indexOf("edge") !== -1
                    || etiqueta.indexOf("junction") !== -1
                    || s.archivoNorm === "temp1_input")
                preferidos.push(s)
            else
                resto.push(s)
        }

        var lista = preferidos.length > 0 ? preferidos : resto
        var maximo = null
        for (var j = 0; j < lista.length; j++) {
            if (!maximo || lista[j].valor > maximo.valor)
                maximo = lista[j]
        }
        return maximo
    }

    function elegirTempNvme(sensores) {
        var mejor = null
        var mejorPuntaje = -1

        for (var i = 0; i < sensores.length; i++) {
            var s = sensores[i]
            if (s.chipNorm.indexOf("nvme") === -1)
                continue

            var puntaje = 0
            if (s.etiquetaNorm.indexOf("composite") !== -1)
                puntaje = 3
            else if (s.archivoNorm === "temp1_input")
                puntaje = 2
            else if (s.etiquetaNorm.indexOf("sensor") !== -1)
                puntaje = 1

            if (puntaje > mejorPuntaje) {
                mejor = s
                mejorPuntaje = puntaje
            }
        }

        return mejor
    }

    function elegirTempWifi(sensores) {
        var patrones = ["wifi", "iwlwifi", "wlan", "mt79", "ath", "brcm", "rtw", "rtl8"]
        var maximo = null

        for (var i = 0; i < sensores.length; i++) {
            var s = sensores[i]
            var coincide = false
            for (var j = 0; j < patrones.length; j++) {
                if (s.chipNorm.indexOf(patrones[j]) !== -1) {
                    coincide = true
                    break
                }
            }
            if (!coincide)
                continue
            if (!maximo || s.valor > maximo.valor)
                maximo = s
        }

        return maximo
    }

    function cambiarInterfazRed() {
        if (interfacesRed.length <= 1)
            return

        var indice = -1
        for (var i = 0; i < interfacesRed.length; i++) {
            if (interfacesRed[i].nombre === interfazRed) {
                indice = i
                break
            }
        }

        var siguiente = interfacesRed[(indice + 1) % interfacesRed.length]
        if (!siguiente)
            return

        interfazSeleccionada = siguiente.nombre
        interfazRed = siguiente.nombre
        redRxHistorial = []
        redTxHistorial = []
        redRx = 0
        redTx = 0
        rxAnterior = -1
        txAnterior = -1
        tiempoAnterior = 0
    }

    function actualizar(texto) {
        if (!texto)
            return

        var seccion = ""
        var lineas = texto.split("\n")

        var totalKb = 0
        var disponibleKb = 0

        var discosNuevos = []
        var sensoresBrutos = []
        var ifacesNuevas = []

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
                else if (linea === "@@IFACES@@")
                    seccion = "ifaces"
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
                if (camposTemp.length < 6)
                    continue

                var origen = camposTemp[1]
                var chip = camposTemp[2]
                var archivo = camposTemp[3]
                var etiqueta = camposTemp.slice(4, camposTemp.length - 1).join("|")
                var crudo = Number(camposTemp[camposTemp.length - 1])
                if (!isFinite(crudo))
                    continue

                var temp = crudo / 1000
                if (temp <= -50 || temp > 200)
                    continue

                sensoresBrutos.push({
                    origen: origen,
                    chip: chip,
                    archivo: archivo,
                    etiqueta: etiqueta,
                    chipNorm: normalizarTexto(chip),
                    archivoNorm: normalizarTexto(archivo),
                    etiquetaNorm: normalizarTexto(etiqueta),
                    valor: temp
                })
            } else if (seccion === "ifaces") {
                if (linea.indexOf("IFACE|") !== 0)
                    continue

                var camposIf = linea.split("|")
                if (camposIf.length < 6)
                    continue

                ifacesNuevas.push({
                    nombre: camposIf[1],
                    tipo: camposIf[2],
                    estado: camposIf[3],
                    rx: Number(camposIf[4]) || 0,
                    tx: Number(camposIf[5]) || 0
                })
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

        var cpu = elegirTempCpu(sensoresBrutos)
        var gpu = elegirTempGpu(sensoresBrutos)
        var nvme = elegirTempNvme(sensoresBrutos)
        var wifi = elegirTempWifi(sensoresBrutos)

        tempCpu = cpu ? cpu.valor : -1
        tempGpu = gpu ? gpu.valor : -1
        tempNvme = nvme ? nvme.valor : -1
        tempWifi = wifi ? wifi.valor : -1

        sensoresTemp = [
            {
                etiqueta: "CPU",
                temperatura: tempCpu,
                limite: 85,
                chip: cpu ? cpu.chip.toUpperCase() : "SIN SENSOR"
            },
            {
                etiqueta: "GPU",
                temperatura: tempGpu,
                limite: 85,
                chip: gpu ? gpu.chip.toUpperCase() : "SIN SENSOR"
            },
            {
                etiqueta: "NVME",
                temperatura: tempNvme,
                limite: 70,
                chip: nvme ? nvme.chip.toUpperCase() : "SIN SENSOR"
            },
            {
                etiqueta: "WIFI",
                temperatura: tempWifi,
                limite: 70,
                chip: wifi ? wifi.chip.toUpperCase() : "SIN SENSOR"
            }
        ]

        interfacesRed = ifacesNuevas

        var interfazActiva = null

        for (var j = 0; j < ifacesNuevas.length; j++) {
            if (ifacesNuevas[j].nombre === interfazSeleccionada) {
                interfazActiva = ifacesNuevas[j]
                break
            }
        }

        if (!interfazActiva && interfazSeleccionada.length > 0)
            interfazSeleccionada = ""

        if (!interfazActiva) {
            for (var k = 0; k < ifacesNuevas.length; k++) {
                if (ifacesNuevas[k].tipo === "wifi") {
                    interfazActiva = ifacesNuevas[k]
                    break
                }
            }
        }

        if (!interfazActiva && ifacesNuevas.length > 0)
            interfazActiva = ifacesNuevas[0]

        if (interfazActiva) {
            var nombreIf = interfazActiva.nombre
            var rxEncontrado = interfazActiva.rx
            var txEncontrado = interfazActiva.tx
            var ahora = Date.now()
            var dt = tiempoAnterior > 0 ? (ahora - tiempoAnterior) / 1000 : 0

            if (interfazRed === nombreIf
                    && dt > 0
                    && rxAnterior >= 0
                    && txAnterior >= 0
                    && rxEncontrado >= rxAnterior
                    && txEncontrado >= txAnterior) {
                redRx = (rxEncontrado - rxAnterior) / dt
                redTx = (txEncontrado - txAnterior) / dt
            } else {
                redRx = 0
                redTx = 0
            }

            interfazRed = nombreIf
            rxAnterior = rxEncontrado
            txAnterior = txEncontrado
            tiempoAnterior = ahora
        } else {
            interfazRed = ""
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
                    font.family: Ui.fuente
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
                    font.family: Ui.fuente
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
                font.family: Ui.fuente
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
        property string chip: "SIN SENSOR"

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: Ui.s(62)

        color: dashboard.colPanel
        radius: Ui.s(2)
        border.width: Math.max(1, Ui.s(1))
        border.color: dashboard.colSoftLine

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: Ui.s(10)
            anchors.rightMargin: Ui.s(10)
            anchors.topMargin: Ui.s(7)
            anchors.bottomMargin: Ui.s(6)
            spacing: Ui.s(1)

            Text {
                text: celda.etiqueta
                color: dashboard.colDim
                font.family: Ui.fuente
                font.pixelSize: Ui.s(8)
                font.letterSpacing: Ui.f(0.8)
            }

            Text {
                text: celda.temperatura < 0
                    ? "—"
                    : Math.round(celda.temperatura) + "°C"
                color: celda.temperatura < 0
                    ? dashboard.colDim
                    : (celda.temperatura >= celda.limite
                        ? dashboard.colWarning
                        : dashboard.colText)
                font.family: Ui.fuente
                font.pixelSize: Ui.s(16)
            }

            Text {
                Layout.fillWidth: true
                text: celda.chip
                color: dashboard.colDim
                font.family: Ui.fuente
                font.pixelSize: Ui.s(7)
                font.letterSpacing: Ui.f(0.6)
                elide: Text.ElideRight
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
            "    echo \"TEMP|hwmon|$n|${f##*/}|$l|$(cat \"$f\" 2>/dev/null)\"",
            "  done",
            "done",
            "for z in /sys/class/thermal/thermal_zone*; do",
            "  [ -r \"$z/temp\" ] || continue",
            "  t=$(cat \"$z/type\" 2>/dev/null)",
            "  echo \"TEMP|thermal|$t|${z##*/}||$(cat \"$z/temp\" 2>/dev/null)\"",
            "done",
            "echo @@IFACES@@",
            "awk '$2 == \"00000000\" && $8 == \"00000000\" { print $1 }' /proc/net/route 2>/dev/null | sort -u | while read -r iface; do",
            "  [ -n \"$iface\" ] || continue",
            "  case \"$iface\" in lo|tun*|wg*|tailscale*|docker*|virbr*|br-*|veth*|podman*|cni*|dummy*) continue ;; esac",
            "  d=\"/sys/class/net/$iface\"",
            "  [ -d \"$d\" ] || continue",
            "  estado=$(cat \"$d/operstate\" 2>/dev/null)",
            "  case \"$estado\" in up|unknown) ;; *) continue ;; esac",
            "  if [ -d \"$d/wireless\" ] || [ -d \"$d/phy80211\" ]; then tipo=wifi; else tipo=ethernet; fi",
            "  rx=$(cat \"$d/statistics/rx_bytes\" 2>/dev/null || echo 0)",
            "  tx=$(cat \"$d/statistics/tx_bytes\" 2>/dev/null || echo 0)",
            "  echo \"IFACE|$iface|$tipo|$estado|$rx|$tx\"",
            "done"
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
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(11)
                        font.letterSpacing: Ui.f(1.0)
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "YORHA // ESC"
                        color: dashboard.colDim
                        font.family: Ui.fuente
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
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(9)
                            font.letterSpacing: Ui.f(1.0)
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: Ui.s(8)
                        rowSpacing: Ui.s(8)

                        Repeater {
                            model: dashboard.sensoresTemp

                            delegate: CeldaTemperatura {
                                required property var modelData

                                etiqueta: modelData.etiqueta
                                temperatura: modelData.temperatura
                                limite: modelData.limite
                                chip: modelData.chip
                            }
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
                            font.family: Ui.fuente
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
                                    font.family: Ui.fuente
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
                                    font.family: Ui.fuente
                                    font.pixelSize: Ui.s(10)
                                }

                                Text {
                                    Layout.preferredWidth: Ui.s(104)
                                    horizontalAlignment: Text.AlignRight
                                    text: modelData.usadoGb.toFixed(1) + " / "
                                        + modelData.totalGb.toFixed(1) + " GB"
                                    color: dashboard.colDim
                                    font.family: Ui.fuente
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
                                    + (dashboard.interfacesRed.length > 1
                                        ? " · CLIC" : "")
                                color: dashboard.colMuted
                                font.family: Ui.fuente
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
                                    font.family: Ui.fuente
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
                                    font.family: Ui.fuente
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

                    MouseArea {
                        anchors.fill: parent
                        enabled: dashboard.interfacesRed.length > 1
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: dashboard.cambiarInterfazRed()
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
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(9)
                            font.letterSpacing: Ui.f(1.0)
                        }

                        Text {
                            text: dashboard.bandeja.length > 0
                                ? dashboard.bandeja.length + " ACTIVAS"
                                : "NINGUNA"
                            color: dashboard.colDim
                            font.family: Ui.fuente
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
                                                font.family: Ui.fuente
                                                font.pixelSize: Ui.s(9)
                                                font.letterSpacing: Ui.f(0.4)
                                            }

                                            Text {
                                                visible: text.length > 0
                                                text: celdaBandeja.modelData.tooltipDescription
                                                    || celdaBandeja.modelData.title
                                                    || ""
                                                color: "#A49B8C"
                                                font.family: Ui.fuente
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
                            font.family: Ui.fuente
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
                        font.family: Ui.fuente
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
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(0.5)
                    }
                }
            }
        }
    }
}
