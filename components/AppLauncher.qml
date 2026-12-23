import QtQuick
import QtQuick.Layouts
import Quickshell

// Lanzador de aplicaciones estilo YoRHa / NieR:Automata.
// Lista las aplicaciones instaladas usando DesktopEntries y las muestra en
// una rejilla con búsqueda y navegación por teclado.
Rectangle {
    id: root

    // Estado controlado desde el exterior
    property bool open: false
    property string query: ""
    property int selectedIndex: -1
    property real availableWidth: 0
    property real availableHeight: 0
    readonly property int columns: Math.max(
        4,
        Math.min(6, Math.floor(width / Ui.s(128)))
    )

    signal closeRequested()

    // Paleta YoRHa
    readonly property color colBackground: Theme.colBackground
    readonly property color colPanel: Theme.colPanel
    readonly property color colHover: Theme.colHoverSoft
    readonly property color colLine: Theme.colLine
    readonly property color colMuted: Theme.colMuted
    readonly property color colText: Theme.colText
    readonly property color colAccent: Theme.colAccent
    readonly property color colDim: Theme.colDim

    // Aplicaciones instaladas (entradas .desktop visibles)
    readonly property var entries: DesktopEntries.applications.values

    // Lista filtrada por nombre, comentario o palabra clave.
    // Las coincidencias se ordenan por relevancia: primero las del nombre
    // (exacta, prefijo o contenida) y después las que solo coinciden en
    // comentario, palabras clave o exec. Así, al buscar "steam", el cliente
    // Steam aparece primero y no sepultado entre los juegos (cuyo exec es
    // "steam steam://rungameid/..."). Dentro de cada grupo, alfabético.
    readonly property var filteredApps: {
        var list = entries
        if (!list)
            return []

        var q = query.trim().toLowerCase()
        var out = []
        for (var i = 0; i < list.length; i++) {
            var entry = list[i]
            if (!entry || entry.noDisplay)
                continue

            var name = String(entry.name || "")
            if (name.length === 0)
                continue

            // Descartar entradas cuyo icono declarado no resuelve (p. ej. .desktop
            // de WineZGUI que apuntan a PNG ya inexistentes en el prefix)
            if (entry.icon && root.iconSource(entry) === "")
                continue

            var nombre = name.toLowerCase()
            var score = 0

            if (q.length > 0) {
                if (nombre === q) {
                    score = 3
                } else if (nombre.indexOf(q) === 0) {
                    score = 2
                } else if (nombre.indexOf(q) !== -1) {
                    score = 1
                } else {
                    var haystack = (nombre + " " + String(entry.genericName || "").toLowerCase()
                        + " " + String(entry.comment || "").toLowerCase()
                        + " " + String(entry.execString || "").toLowerCase())
                    if (entry.keywords && entry.keywords.length)
                        haystack += " " + String(entry.keywords.join(" ")).toLowerCase()

                    if (haystack.indexOf(q) === -1)
                        continue
                }
            }

            out.push({ entry: entry, score: score })
        }

        out.sort(function(a, b) {
            if (a.score !== b.score)
                return b.score - a.score
            return String(a.entry.name).localeCompare(String(b.entry.name))
        })

        var resultado = []
        for (var j = 0; j < out.length; j++)
            resultado.push(out[j].entry)
        return resultado
    }

    onFilteredAppsChanged: {
        if (selectedIndex >= filteredApps.length)
            selectedIndex = filteredApps.length > 0 ? 0 : -1
        else if (selectedIndex < 0 && filteredApps.length > 0)
            selectedIndex = 0
    }

    onOpenChanged: {
        if (open) {
            query = ""
            searchInput.text = ""
            selectedIndex = filteredApps.length > 0 ? 0 : -1
            grid.positionViewAtBeginning()
            Qt.callLater(function() {
                searchInput.forceActiveFocus()
            })
        }
    }

    function focusSearch() {
        searchInput.forceActiveFocus()
    }

    function steamAppId(entry) {
        if (!entry)
            return ""
        var texto = String(entry.execString || "")
        var m = texto.match(/(?:rungameid\/|applaunch\s+)(\d+)/i)
        return m ? m[1] : ""
    }

    function iconSource(entry) {
        if (!entry || !entry.icon)
            return ""

        // Si el .desktop pide el icono genérico de Steam (p. ej. Project Zomboid),
        // usar el icono específico del juego si existe en el tema
        if (String(entry.icon).toLowerCase() === "steam") {
            var appId = steamAppId(entry)
            if (appId.length > 0) {
                var steamIcon = Quickshell.iconPath("steam_icon_" + appId, true)
                if (steamIcon.length > 0)
                    return steamIcon
            }
        }

        // Resuelve nombres del tema y rutas absolutas; devuelve "" si no existe
        return Quickshell.iconPath(entry.icon, true)
    }

    function initials(name) {
        var clean = String(name || "").replace(/[^A-Za-z0-9ÁÉÍÓÚÜÑáéíóúüñ]/g, "")
        if (clean.length === 0)
            return "?"
        return clean.slice(0, 2).toUpperCase()
    }

    function moveSelection(delta) {
        if (filteredApps.length === 0)
            return
        var next = selectedIndex + delta
        if (next < 0)
            next = 0
        if (next >= filteredApps.length)
            next = filteredApps.length - 1
        selectedIndex = next
        grid.positionViewAtIndex(selectedIndex, GridView.Contain)
    }

    function launch(entry) {
        if (!entry)
            return

        var args = []
        var cmd = entry.command
        if (cmd && cmd.length > 0) {
            for (var i = 0; i < cmd.length; i++)
                args.push(String(cmd[i]))
        } else if (entry.execString) {
            args = ["sh", "-c", entry.execString]
        }

        if (args.length === 0)
            return

        if (entry.runInTerminal)
            args = ["alacritty", "-e"].concat(args)

        Quickshell.execDetached(args)
        root.closeRequested()
    }

    // Dimensiones y aspecto del panel (responsivo al tamaño de pantalla)
    width: availableWidth > 0
        ? Math.min(Ui.s(640), Math.round(availableWidth * 0.9))
        : Ui.s(640)
    height: availableHeight > 0
        ? Math.min(Ui.s(480), Math.round(availableHeight * 0.85))
        : Ui.s(480)
    color: colBackground
    radius: Ui.s(2)
    border.width: Math.max(1, Ui.s(1))
    border.color: colLine
    transformOrigin: Item.Center
    scale: open ? 1.0 : 0.97
    opacity: open ? 1.0 : 0.0

    Behavior on scale {
        NumberAnimation {
            duration: 160
            easing.type: Easing.OutCubic
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: 140
        }
    }

    // Cabecera técnica
    Row {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: Ui.s(16)
        anchors.leftMargin: Ui.s(20)
        anchors.rightMargin: Ui.s(20)

        Text {
            width: parent.width - counter.width
            text: "APLICACIONES // SISTEMA"
            color: colAccent
            font.family: Ui.fuente
            font.pixelSize: Ui.s(11)
            font.letterSpacing: Ui.f(1.2)
        }

        Text {
            id: counter
            text: root.filteredApps.length + " / " + root.entries.length
            color: colDim
            font.family: Ui.fuente
            font.pixelSize: Ui.s(10)
            font.letterSpacing: Ui.f(1.0)
        }
    }

    // Línea fina bajo la cabecera
    Rectangle {
        id: headerRule
        anchors.top: parent.top
        anchors.topMargin: Ui.s(44)
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Ui.s(20)
        anchors.rightMargin: Ui.s(20)
        height: Math.max(1, Ui.s(1))
        color: Theme.colSoftLine
    }

    // Campo de búsqueda
    Rectangle {
        id: searchBox
        anchors.top: headerRule.bottom
        anchors.topMargin: Ui.s(14)
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Ui.s(20)
        anchors.rightMargin: Ui.s(20)
        height: Ui.s(42)
        color: colPanel
        radius: Ui.s(1)
        border.width: Math.max(1, Ui.s(1))
        border.color: searchInput.activeFocus ? colAccent : colLine

        Behavior on border.color {
            ColorAnimation { duration: 120 }
        }

        Image {
            anchors.left: parent.left
            anchors.leftMargin: Ui.s(12)
            anchors.verticalCenter: parent.verticalCenter
            width: Ui.s(18)
            height: Ui.s(18)
            source: Qt.resolvedUrl("../assets/icons/search.svg")
            sourceSize.width: Ui.s(18)
            sourceSize.height: Ui.s(18)
            fillMode: Image.PreserveAspectFit
        }

        TextInput {
            id: searchInput
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.leftMargin: Ui.s(42)
            anchors.right: parent.right
            anchors.rightMargin: Ui.s(12)
            verticalAlignment: TextInput.AlignVCenter
            color: colText
            selectionColor: colAccent
            selectedTextColor: Theme.colBar
            font.family: Ui.fuente
            font.pixelSize: Ui.s(14)
            clip: true
            selectByMouse: true
            focus: true

            onTextEdited: {
                root.query = text
                root.selectedIndex = root.filteredApps.length > 0 ? 0 : -1
                grid.positionViewAtBeginning()
            }

            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                    root.closeRequested()
                    event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (root.selectedIndex >= 0 && root.selectedIndex < root.filteredApps.length)
                        root.launch(root.filteredApps[root.selectedIndex])
                    event.accepted = true
                } else if (event.key === Qt.Key_Down) {
                    root.moveSelection(root.columns)
                    event.accepted = true
                } else if (event.key === Qt.Key_Up) {
                    root.moveSelection(-root.columns)
                    event.accepted = true
                } else if (event.key === Qt.Key_Right) {
                    root.moveSelection(1)
                    event.accepted = true
                } else if (event.key === Qt.Key_Left) {
                    root.moveSelection(-1)
                    event.accepted = true
                }
            }
        }

        // Texto de ayuda cuando no hay búsqueda
        Text {
            anchors.left: parent.left
            anchors.leftMargin: Ui.s(42)
            anchors.verticalCenter: parent.verticalCenter
            visible: root.query.length === 0
            text: "Buscar aplicaciones..."
            color: colDim
            font.family: Ui.fuente
            font.pixelSize: Ui.s(13)
        }
    }

    // Rejilla de aplicaciones
    GridView {
        id: grid
        anchors.top: searchBox.bottom
        anchors.topMargin: Ui.s(10)
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: footer.top
        anchors.leftMargin: Ui.s(20)
        anchors.rightMargin: Ui.s(20)
        anchors.bottomMargin: Ui.s(6)
        cellWidth: width / root.columns
        cellHeight: Ui.s(104)
        clip: true
        model: root.filteredApps
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        flow: GridView.FlowLeftToRight

        delegate: Item {
            id: cell
            required property var modelData
            required property int index

            readonly property bool selected: index === root.selectedIndex
            readonly property var entry: modelData
            readonly property string resolvedIcon: root.iconSource(modelData)

            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: Ui.s(4)
                radius: Ui.s(1)
                color: cell.selected
                    ? root.colHover
                    : (pointer.containsMouse ? Theme.colPanelAlt : "transparent")
                border.width: Math.max(1, Ui.s(1))
                border.color: cell.selected
                    ? root.colAccent
                    : (pointer.containsMouse ? root.colLine : "transparent")

                Behavior on color {
                    ColorAnimation { duration: 90 }
                }

                // Marca superior de selección
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: Math.max(2, Ui.s(2))
                    color: root.colAccent
                    visible: cell.selected
                }

                Column {
                    anchors.centerIn: parent
                    spacing: Ui.s(7)
                    width: parent.width - Ui.s(12)

                    Item {
                        width: Ui.s(40)
                        height: Ui.s(40)
                        anchors.horizontalCenter: parent.horizontalCenter

                        Image {
                            id: iconImage
                            anchors.fill: parent
                            source: cell.resolvedIcon
                            sourceSize.width: Ui.s(40)
                            sourceSize.height: Ui.s(40)
                            fillMode: Image.PreserveAspectFit
                            visible: cell.resolvedIcon.length > 0 && status === Image.Ready
                            asynchronous: false
                        }

                        Rectangle {
                            anchors.fill: parent
                            visible: !iconImage.visible
                            color: "transparent"
                            border.width: Math.max(1, Ui.s(1))
                            border.color: cell.selected ? root.colAccent : root.colLine
                            radius: Ui.s(1)

                            Text {
                                anchors.centerIn: parent
                                text: root.initials(cell.entry.name)
                                color: cell.selected ? root.colText : root.colMuted
                                font.family: Ui.fuente
                                font.pixelSize: Ui.s(13)
                                font.letterSpacing: Ui.f(1)
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: cell.entry.name
                        color: cell.selected ? root.colText : root.colMuted
                        font.family: Ui.fuente
                        font.pixelSize: Ui.s(11)
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        wrapMode: Text.NoWrap
                    }
                }
            }

            MouseArea {
                id: pointer
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.selectedIndex = cell.index
                    root.launch(cell.entry)
                }
            }
        }
    }

    // Mensaje de lista vacía
    Text {
        anchors.top: grid.top
        anchors.bottom: grid.bottom
        anchors.left: grid.left
        anchors.right: grid.right
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        visible: root.filteredApps.length === 0
        text: "SIN RESULTADOS"
        color: colDim
        font.family: Ui.fuente
        font.pixelSize: Ui.s(12)
        font.letterSpacing: Ui.f(1.5)
    }

    // Pie con pistas de teclado
    Item {
        id: footer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Ui.s(20)
        anchors.rightMargin: Ui.s(20)
        anchors.bottomMargin: Ui.s(10)
        height: Ui.s(22)

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.max(1, Ui.s(1))
            color: Theme.colSoftLine
        }

        Text {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            text: "ESC CERRAR   ↑↓←→ NAVEGAR   ENTER ABRIR"
            color: colDim
            font.family: Ui.fuente
            font.pixelSize: Ui.s(9)
            font.letterSpacing: Ui.f(1.0)
        }
    }
}
