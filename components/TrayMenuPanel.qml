pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

// Panel de menú contextual de bandeja con estética YoRHa.
// Renderiza un QsMenuHandle (y recursivamente sus submenús) con el mismo
// lenguaje visual del resto de overlays: marco fino, trazo de acento,
// tipografía monoespaciada y resaltado con barra lateral.
Rectangle {
    id: panelRaiz

    property var menuHandle: null
    property bool menuActivo: true
    property int indiceSubmenu: -1

    signal cerrarMenu()

    readonly property var entradas: {
        var modelo = opener.children
        return modelo ? modelo.values : []
    }

    // Paleta YoRHa
    readonly property color colBackground: Theme.colBackground
    readonly property color colLine: Theme.colLine
    readonly property color colSoftLine: Theme.colSoftLine
    readonly property color colText: Theme.colText
    readonly property color colMuted: Theme.colMuted
    readonly property color colAccent: Theme.colAccent
    readonly property color colDim: Theme.colDim
    readonly property color colHover: Theme.colHover

    readonly property real margenLateral: Ui.s(6)
    readonly property real margenVertical: Ui.s(7)
    readonly property real ancho: Math.max(
        Ui.s(180),
        Math.min(Ui.s(380), anchoContenido + Ui.s(30))
    )

    color: colBackground
    radius: Ui.s(2)
    border.width: Math.max(1, Ui.s(1))
    border.color: colLine

    implicitWidth: ancho
    implicitHeight: columna.implicitHeight + margenVertical * 2

    QsMenuOpener {
        id: opener
        menu: panelRaiz.menuHandle
    }

    FontMetrics {
        id: fuente

        font.family: Ui.fuente
        font.pixelSize: Ui.s(10)
    }

    function textoPrincipal(texto) {
        if (!texto)
            return ""
        var t = String(texto)
        var tab = t.indexOf("\t")
        if (tab >= 0)
            t = t.slice(0, tab)
        return t.replace(/&/g, "").toUpperCase()
    }

    function textoAtajo(texto) {
        if (!texto)
            return ""
        var t = String(texto)
        var tab = t.indexOf("\t")
        return tab >= 0 ? t.slice(tab + 1).toUpperCase() : ""
    }

    function anchoTexto(texto) {
        return fuente.advanceWidth(texto)
            + Math.max(0, texto.length - 1) * Ui.f(0.6)
    }

    readonly property real anchoContenido: {
        var lista = entradas
        var max = 0
        for (var i = 0; i < lista.length; ++i) {
            var e = lista[i]
            if (!e || e.isSeparator)
                continue

            var w = anchoTexto(textoPrincipal(e.text))
            if (e.icon && String(e.icon).length > 0)
                w += Ui.s(20)
            if (e.buttonType !== QsMenuButtonType.None)
                w += Ui.s(16)
            if (e.hasChildren)
                w += Ui.s(16)

            var a = textoAtajo(e.text)
            if (a.length > 0)
                w += anchoTexto(a) + Ui.s(22)

            if (w > max)
                max = w
        }
        return max
    }

    onMenuHandleChanged: indiceSubmenu = -1
    onMenuActivoChanged: {
        if (!menuActivo)
            indiceSubmenu = -1
    }

    function reiniciar() {
        indiceSubmenu = -1
    }

    // Trazo de acento superior
    Rectangle {
        x: Ui.s(1)
        y: Ui.s(1)
        width: Ui.s(48)
        height: Math.max(1, Ui.s(2))
        color: panelRaiz.colAccent
    }

    Column {
        id: columna

        x: panelRaiz.margenLateral
        y: panelRaiz.margenVertical
        width: panelRaiz.ancho - panelRaiz.margenLateral * 2
        spacing: 0

        Repeater {
            model: panelRaiz.entradas

            delegate: Item {
                id: entrada

                required property var modelData
                required property int index

                readonly property bool separador: modelData ? modelData.isSeparator : true
                readonly property bool habilitado: modelData ? modelData.enabled : false
                readonly property bool tieneHijos: modelData ? modelData.hasChildren : false
                readonly property bool submenuAbierto: panelRaiz.indiceSubmenu === index
                    && tieneHijos && habilitado
                readonly property bool esPrimera: index === 0
                readonly property bool esUltima: index === panelRaiz.entradas.length - 1

                width: columna.width
                height: separador
                    ? ((esPrimera || esUltima) ? 0 : Ui.s(11))
                    : Ui.s(30)
                visible: !separador || (!esPrimera && !esUltima)

                // Separador
                Rectangle {
                    visible: entrada.separador
                    anchors.fill: parent
                    color: "transparent"

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: Ui.s(4)
                        anchors.rightMargin: Ui.s(4)
                        height: Math.max(1, Ui.s(1))
                        color: panelRaiz.colSoftLine
                    }
                }

                // Fila
                Rectangle {
                    id: filaFondo

                    visible: !entrada.separador
                    anchors.fill: parent
                    radius: Ui.s(1)
                    color: (filaMouse.containsMouse && entrada.habilitado)
                            || entrada.submenuAbierto
                        ? panelRaiz.colHover
                        : "transparent"
                    border.width: Math.max(1, Ui.s(1))
                    border.color: (filaMouse.containsMouse && entrada.habilitado)
                            || entrada.submenuAbierto
                        ? panelRaiz.colAccent
                        : "transparent"

                    Behavior on color {
                        ColorAnimation { duration: 100 }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: 100 }
                    }

                    // Marca lateral de selección
                    Rectangle {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: Ui.s(2)
                        height: Math.max(2, parent.height - Ui.s(12))
                        color: panelRaiz.colAccent
                        opacity: entrada.submenuAbierto
                            || (filaMouse.containsMouse && entrada.habilitado)
                            ? 1
                            : 0

                        Behavior on opacity {
                            NumberAnimation { duration: 100 }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Ui.s(9)
                        anchors.rightMargin: Ui.s(8)
                        spacing: Ui.s(6)

                        // Indicador de checkbox / radiobutton
                        Item {
                            visible: entrada.modelData.buttonType !== QsMenuButtonType.None
                            Layout.preferredWidth: Ui.s(12)
                            Layout.preferredHeight: Ui.s(12)
                            Layout.alignment: Qt.AlignVCenter

                            Rectangle {
                                visible: entrada.modelData.buttonType
                                    === QsMenuButtonType.CheckBox
                                anchors.centerIn: parent
                                width: Ui.s(9)
                                height: Ui.s(9)
                                radius: Ui.s(1)
                                color: "transparent"
                                border.width: Math.max(1, Ui.s(1))
                                border.color: entrada.habilitado
                                    ? panelRaiz.colAccent
                                    : panelRaiz.colDim

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Ui.s(5)
                                    height: entrada.modelData.checkState
                                            === Qt.PartiallyChecked
                                        ? Math.max(1, Ui.s(1))
                                        : Ui.s(5)
                                    color: panelRaiz.colAccent
                                    visible: entrada.modelData.checkState === Qt.Checked
                                        || entrada.modelData.checkState
                                            === Qt.PartiallyChecked
                                }
                            }

                            Rectangle {
                                visible: entrada.modelData.buttonType
                                    === QsMenuButtonType.RadioButton
                                anchors.centerIn: parent
                                width: Ui.s(9)
                                height: Ui.s(9)
                                radius: width / 2
                                color: "transparent"
                                border.width: Math.max(1, Ui.s(1))
                                border.color: entrada.habilitado
                                    ? panelRaiz.colAccent
                                    : panelRaiz.colDim

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Ui.s(4)
                                    height: Ui.s(4)
                                    radius: width / 2
                                    color: panelRaiz.colAccent
                                    visible: entrada.modelData.checkState === Qt.Checked
                                }
                            }
                        }

                        // Icono del elemento
                        IconImage {
                            visible: entrada.modelData.icon
                                && String(entrada.modelData.icon).length > 0
                            source: visible ? entrada.modelData.icon : ""
                            implicitSize: Ui.s(14)
                            Layout.preferredWidth: Ui.s(14)
                            Layout.preferredHeight: Ui.s(14)
                            Layout.alignment: Qt.AlignVCenter
                        }

                        // Texto principal
                        Text {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            text: panelRaiz.textoPrincipal(entrada.modelData.text)
                            color: !entrada.habilitado
                                ? panelRaiz.colDim
                                : ((filaMouse.containsMouse || entrada.submenuAbierto)
                                    ? panelRaiz.colText
                                    : panelRaiz.colMuted)
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(10)
                            font.letterSpacing: Ui.f(0.6)
                            elide: Text.ElideRight

                            Behavior on color {
                                ColorAnimation { duration: 100 }
                            }
                        }

                        // Atajo de teclado (texto tras tabulación)
                        Text {
                            visible: panelRaiz.textoAtajo(entrada.modelData.text).length > 0
                            Layout.alignment: Qt.AlignVCenter
                            text: panelRaiz.textoAtajo(entrada.modelData.text)
                            color: panelRaiz.colDim
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(8)
                            font.letterSpacing: Ui.f(0.4)
                        }

                        // Indicador de submenú
                        Text {
                            visible: entrada.tieneHijos
                            Layout.alignment: Qt.AlignVCenter
                            text: "›"
                            color: entrada.submenuAbierto && entrada.habilitado
                                ? panelRaiz.colAccent
                                : panelRaiz.colDim
                            font.family: Ui.fuente
                            font.pixelSize: Ui.s(13)
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: filaMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: entrada.habilitado
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor

                        onEntered: {
                            if (entrada.tieneHijos) {
                                panelRaiz.indiceSubmenu = entrada.index
                            } else if (panelRaiz.indiceSubmenu !== -1
                                    && panelRaiz.indiceSubmenu !== entrada.index) {
                                panelRaiz.indiceSubmenu = -1
                            }
                        }

                        onClicked: function(event) {
                            if (!entrada.habilitado)
                                return

                            if (entrada.tieneHijos) {
                                panelRaiz.indiceSubmenu =
                                    panelRaiz.indiceSubmenu === entrada.index
                                        ? -1
                                        : entrada.index
                                return
                            }

                            if (event.button === Qt.LeftButton) {
                                entrada.modelData.triggered()
                                panelRaiz.cerrarMenu()
                            }
                        }
                    }
                }

                // Submenú emergente (cargado dinámicamente para evitar
                // la instanciación recursiva directa de este componente)
                Loader {
                    id: cargadorSubmenu

                    active: entrada.tieneHijos && panelRaiz.menuActivo
                    source: Qt.resolvedUrl("TraySubmenu.qml")

                    onLoaded: {
                        item.menuHandle = Qt.binding(function() {
                            return entrada.modelData
                        })
                        item.ancla = filaFondo
                        item.abierto = Qt.binding(function() {
                            return entrada.submenuAbierto
                        })
                        item.cerrarMenu.connect(panelRaiz.cerrarMenu)
                    }
                }
            }
        }
    }
}
