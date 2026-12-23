import QtQuick

// Mini gráfica de historial (sparkline) estilo YoRHa.
// series: [{ valores: [n1, n2, ...], color: Theme.colAccent }, ...]
Canvas {
    id: grafico

    property var series: []
    property real valorMaximo: 0 // 0 = escala automática
    property int muestrasMaximas: 32
    property bool mostrarGuia: true
    property color colorGuia: Theme.colHover

    onSeriesChanged: requestPaint()
    onValorMaximoChanged: requestPaint()
    onMuestrasMaximasChanged: requestPaint()
    onColorGuiaChanged: requestPaint()
    onMostrarGuiaChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)

        if (width <= 0 || height <= 0)
            return

        // Líneas de guía horizontales
        if (mostrarGuia) {
            ctx.strokeStyle = colorGuia
            ctx.lineWidth = 1
            ctx.beginPath()
            for (var g = 1; g <= 3; g++) {
                var gy = Math.round((height * g) / 4) + 0.5
                ctx.moveTo(0, gy)
                ctx.lineTo(width, gy)
            }
            ctx.stroke()
        }

        if (!series || series.length === 0)
            return

        var maxDato = 0
        var hayDatos = false

        for (var s = 0; s < series.length; s++) {
            var serie = series[s]
            if (!serie || !serie.valores || serie.valores.length === 0)
                continue

            hayDatos = true
            for (var v = 0; v < serie.valores.length; v++) {
                var valor = Number(serie.valores[v]) || 0
                if (valor > maxDato)
                    maxDato = valor
            }
        }

        if (!hayDatos)
            return

        var tope = valorMaximo > 0
            ? valorMaximo
            : (maxDato > 0 ? maxDato * 1.15 : 1)

        var margenSup = 2
        var margenInf = 2
        var yBase = height - margenInf
        var alto = yBase - margenSup
        var total = Math.max(2, muestrasMaximas)

        for (var i = 0; i < series.length; i++) {
            var datos = series[i] ? series[i].valores : null
            if (!datos || datos.length === 0)
                continue

            var colorLinea = series[i].color || Theme.colAccent
            var n = Math.min(datos.length, total)
            var inicio = total - n
            var puntos = []

            for (var p = 0; p < n; p++) {
                var val = Math.max(0, Math.min(tope, Number(datos[datos.length - n + p]) || 0))
                var x = width * (inicio + p) / (total - 1)
                var y = yBase - (val / tope) * alto
                puntos.push({ x: x, y: y })
            }

            if (puntos.length > 0) {
                // Relleno sutil bajo la línea
                if (puntos.length > 1) {
                    ctx.beginPath()
                    ctx.moveTo(puntos[0].x, yBase)
                    for (var k = 0; k < puntos.length; k++)
                        ctx.lineTo(puntos[k].x, puntos[k].y)
                    ctx.lineTo(puntos[puntos.length - 1].x, yBase)
                    ctx.closePath()
                    ctx.globalAlpha = 0.10
                    ctx.fillStyle = colorLinea
                    ctx.fill()
                    ctx.globalAlpha = 1
                }

                // Línea
                ctx.beginPath()
                ctx.moveTo(puntos[0].x, puntos[0].y)
                for (var j = 1; j < puntos.length; j++)
                    ctx.lineTo(puntos[j].x, puntos[j].y)
                ctx.strokeStyle = colorLinea
                ctx.lineWidth = 1.25
                ctx.lineJoin = "round"
                ctx.lineCap = "round"
                ctx.stroke()

                // Punto final
                var ultimo = puntos[puntos.length - 1]
                ctx.beginPath()
                ctx.arc(ultimo.x, ultimo.y, 1.4, 0, Math.PI * 2)
                ctx.fillStyle = colorLinea
                ctx.fill()
            }
        }
    }
}
