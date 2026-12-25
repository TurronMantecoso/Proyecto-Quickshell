pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"

// Calendario mensual simple, estilo YoRHa.
// Se abre al hacer clic en el reloj de la barra.
PanelWindow {
    id: calendario

    property bool open: false
    property bool cerrando: false

    property int anio: 2026
    property int mes: 0

    property int selAnio: 2026
    property int selMes: 0
    property int selDia: 1

    property int hoyAnio: 2026
    property int hoyMes: 0
    property int hoyDia: 1

    // Geometría fija del panel: evita que las celdas dependan del ancho
    // medido del Grid/Row (eso provocaba un bucle de relayout y lag).
    readonly property real anchoPanel: Math.min(Ui.s(304), width - Ui.s(24))
    readonly property real anchoContenido: anchoPanel - Ui.s(16) * 2
    readonly property real anchoCelda: (anchoContenido - Ui.s(2) * 6) / 7

    // Calculados una sola vez por mes, no por cada celda
    readonly property int diasMes: new Date(anio, mes + 1, 0).getDate()
    readonly property int offsetInicio: (new Date(anio, mes, 1).getDay() + 6) % 7

    readonly property var meses: [
        "ENERO", "FEBRERO", "MARZO", "ABRIL", "MAYO", "JUNIO",
        "JULIO", "AGOSTO", "SEPTIEMBRE", "OCTUBRE", "NOVIEMBRE", "DICIEMBRE"
    ]
    readonly property var mesesCortos: [
        "ENE", "FEB", "MAR", "ABR", "MAY", "JUN",
        "JUL", "AGO", "SEP", "OCT", "NOV", "DIC"
    ]
    readonly property var diasSemana: ["LUN", "MAR", "MIÉ", "JUE", "VIE", "SÁB", "DOM"]

    signal closeRequested()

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
    WlrLayershell.namespace: "quickshell-calendar"
    WlrLayershell.keyboardFocus: open
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    onOpenChanged: {
        if (open) {
            cerrarTimer.stop()
            cerrando = false
            reiniciar()
        } else if (!cerrando) {
            cerrando = true
            cerrarTimer.restart()
        }
    }

    function reiniciar() {
        var d = new Date()
        hoyAnio = d.getFullYear()
        hoyMes = d.getMonth()
        hoyDia = d.getDate()

        anio = hoyAnio
        mes = hoyMes
        selAnio = hoyAnio
        selMes = hoyMes
        selDia = hoyDia
    }

    function cambiarMes(delta) {
        var d = new Date(anio, mes + delta, 1)
        anio = d.getFullYear()
        mes = d.getMonth()
    }

    function seleccionarDia(dia) {
        selAnio = anio
        selMes = mes
        selDia = dia
    }

    function volverHoy() {
        var d = new Date()
        hoyAnio = d.getFullYear()
        hoyMes = d.getMonth()
        hoyDia = d.getDate()

        anio = hoyAnio
        mes = hoyMes
        selAnio = hoyAnio
        selMes = hoyMes
        selDia = hoyDia
    }

    function textoSeleccion() {
        return selDia + " " + mesesCortos[selMes] + " " + selAnio
    }

    component BotonCalendario: Rectangle {
        id: boton

        property string texto: ""
        property real tamanoTexto: Ui.s(11)

        signal clicked()

        Layout.preferredWidth: Math.max(Ui.s(24), etiqueta.implicitWidth + Ui.s(12))
        Layout.preferredHeight: Ui.s(24)
        Layout.alignment: Qt.AlignVCenter

        radius: Ui.s(1)
        color: pointer.containsMouse ? Theme.colHover : "transparent"
        border.width: Math.max(1, Ui.s(1))
        border.color: pointer.containsMouse ? Theme.colAccent : Theme.colSoftLine

        Behavior on color {
            ColorAnimation { duration: 120 }
        }
        Behavior on border.color {
            ColorAnimation { duration: 120 }
        }

        Text {
            id: etiqueta

            anchors.centerIn: parent
            text: boton.texto
            color: pointer.containsMouse ? Theme.colText : Theme.colMuted
            font.family: Ui.fuente
            font.pixelSize: boton.tamanoTexto
            font.letterSpacing: Ui.f(0.5)

            Behavior on color {
                ColorAnimation { duration: 120 }
            }
        }

        MouseArea {
            id: pointer

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: boton.clicked()
        }
    }

    Timer {
        id: cerrarTimer

        interval: 210
        repeat: false

        onTriggered: calendario.cerrando = false
    }

    Item {
        id: backdrop

        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: calendario.closeRequested()

        // Clic fuera del panel: cerrar
        MouseArea {
            anchors.fill: parent
            onClicked: calendario.closeRequested()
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

            width: calendario.anchoPanel
            height: contenido.implicitHeight + Ui.s(32)

            color: Theme.colBar
            radius: Ui.s(2)

            opacity: calendario.open ? 1 : 0
            scale: calendario.open ? 1 : 0.97
            transformOrigin: Item.TopRight

            transform: Translate {
                y: calendario.open ? 0 : -(card.height + Ui.s(12))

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

            // Bordes laterales e inferior (sin borde superior para quedar
            // unida a la barra superior).
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(1, Ui.s(1))
                color: calendario.colLine
            }

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(1, Ui.s(1))
                color: calendario.colLine
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Math.max(1, Ui.s(1))
                color: calendario.colLine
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
                        color: calendario.colAccent
                    }

                    Text {
                        text: "CALENDARIO"
                        color: calendario.colText
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(11)
                        font.letterSpacing: Ui.f(1.0)
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "YORHA // ESC"
                        color: calendario.colDim
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(1.0)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Ui.s(1))
                    color: calendario.colLine
                    opacity: 0.6
                }

                // Navegación de mes
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(8)

                    BotonCalendario {
                        texto: "<"
                        onClicked: calendario.cambiarMes(-1)
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: calendario.meses[calendario.mes] + " " + calendario.anio
                        color: calendario.colText
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(12)
                        font.letterSpacing: Ui.f(1.2)
                    }

                    BotonCalendario {
                        texto: ">"
                        onClicked: calendario.cambiarMes(1)
                    }
                }

                // Días de la semana
                Row {
                    id: semanaRow

                    Layout.fillWidth: true
                    spacing: Ui.s(2)

                    Repeater {
                        model: calendario.diasSemana

                        delegate: Text {
                            required property string modelData

                            width: calendario.anchoCelda
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            color: calendario.colDim
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.6)
                        }
                    }
                }

                // Días del mes (6 filas x 7 columnas)
                Grid {
                    id: diasGrid

                    Layout.fillWidth: true
                    Layout.preferredHeight: Ui.s(178)
                    columns: 7
                    spacing: Ui.s(2)

                    Repeater {
                        model: 42

                        delegate: Rectangle {
                            id: celdaDia

                            required property int index

                            readonly property int dia: index - calendario.offsetInicio + 1
                            readonly property bool valido: dia >= 1 && dia <= calendario.diasMes
                            readonly property bool esHoy: valido
                                && dia === calendario.hoyDia
                                && calendario.mes === calendario.hoyMes
                                && calendario.anio === calendario.hoyAnio
                            readonly property bool esSeleccionado: valido
                                && dia === calendario.selDia
                                && calendario.mes === calendario.selMes
                                && calendario.anio === calendario.selAnio
                            readonly property bool esFinDeSemana: index % 7 >= 5

                            width: calendario.anchoCelda
                            height: Ui.s(28)
                            radius: Ui.s(1)

                            color: esHoy
                                ? Theme.colAccent
                                : esSeleccionado
                                    ? Theme.colHover
                                    : (diaPointer.containsMouse && valido
                                        ? Theme.colHoverSoft
                                        : "transparent")

                            border.width: esSeleccionado && !esHoy
                                ? Math.max(1, Ui.s(1))
                                : 0
                            border.color: Theme.colAccent

                            Behavior on color {
                                ColorAnimation { duration: 120 }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: celdaDia.valido ? String(celdaDia.dia) : ""
                                color: celdaDia.esHoy
                                    ? Theme.colBackground
                                    : celdaDia.esSeleccionado
                                        || diaPointer.containsMouse
                                            ? Theme.colText
                                            : celdaDia.esFinDeSemana
                                                ? Theme.colDim
                                                : Theme.colMuted
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(11)

                                Behavior on color {
                                    ColorAnimation { duration: 120 }
                                }
                            }

                            MouseArea {
                                id: diaPointer

                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: celdaDia.valido
                                cursorShape: celdaDia.valido
                                    ? Qt.PointingHandCursor
                                    : Qt.ArrowCursor

                                onClicked: calendario.seleccionarDia(celdaDia.dia)
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(1, Ui.s(1))
                    color: calendario.colLine
                    opacity: 0.45
                }

                // Pie: fecha seleccionada y botón HOY
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Ui.s(8)

                    Text {
                        Layout.fillWidth: true
                        text: "SELECCIÓN " + calendario.textoSeleccion()
                        color: calendario.colMuted
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(9)
                        font.letterSpacing: Ui.f(0.5)
                        elide: Text.ElideRight
                    }

                    BotonCalendario {
                        texto: "HOY"
                        tamanoTexto: Ui.s(9)
                        onClicked: calendario.volverHoy()
                    }
                }
            }
        }
        }
    }
}
