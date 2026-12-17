import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland

RowLayout {
    id: focusedWindow

    spacing: Ui.s(10)

    // Transición suave al cambiar de ventana activa
    SequentialAnimation {
        id: animarVentana

        NumberAnimation {
            target: focusedWindow
            property: "opacity"
            from: 0.35
            to: 1.0
            duration: 200
            easing.type: Easing.OutCubic
        }
    }

    onVentanaChanged: animarVentana.restart()

    property var ventana: Hyprland.activeToplevel

    // AppId de Wayland; si viene vacío, se usa la clase reportada por Hyprland
    property string clase: {
        var appId = ventana?.wayland?.appId ?? ""
        if (appId.length > 0)
            return appId
        return ventana?.lastIpcObject?.class ?? ""
    }

    property bool tieneVentana: !!ventana && clase.length > 0

    // Búsqueda de la entrada .desktop correspondiente
    property var aplicacion: {
        var entries = DesktopEntries.applications.values
        return buscarAplicacion(clase, entries)
    }

    property string nombreAplicacion:
        aplicacion?.name ?? (clase.length > 0 ? clase : "Aplicación desconocida")

    property string titulo: {
        var t = ventana?.title ?? ""
        if (t.length > 0)
            return t
        return aplicacion?.name ?? "Sin ventana"
    }

    property string iconoFuente: {
        if (!aplicacion || !aplicacion.icon)
            return ""
        return Quickshell.iconPath(aplicacion.icon, true)
    }

    property string iniciales: {
        var base = String(aplicacion?.name ?? clase ?? "").replace(/[^A-Za-z0-9ÁÉÍÓÚÜÑáéíóúüñ]/g, "")
        if (base.length === 0)
            return "?"
        return base.slice(0, 2).toUpperCase()
    }

    function normalizar(texto) {
        return String(texto || "").toLowerCase().replace(/[^a-z0-9]/g, "")
    }

    // Último segmento de un identificador (p. ej. "org.gnome.Nautilus" -> "nautilus")
    function segmentoFinal(texto) {
        var partes = String(texto || "").toLowerCase().split(/[.\/]/).filter(function(p) {
            return p.length > 0
        })
        return partes.length > 0 ? normalizar(partes[partes.length - 1]) : ""
    }

    function buscarAplicacion(claseActual, entries) {
        var c = String(claseActual || "").toLowerCase()
        if (c.length === 0)
            return null

        var candidatos = entries ?? []
        var cn = normalizar(c)
        var cs = segmentoFinal(c)
        var i

        // 1. Coincidencia directa por ID de la entrada (con o sin .desktop)
        for (i = 0; i < candidatos.length; i++) {
            var e = candidatos[i]
            var idBase = String(e.id || "").toLowerCase().replace(/\.desktop$/, "")
            if (idBase === c || normalizar(idBase) === cn)
                return e
        }

        // 2. Coincidencia por StartupWMClass (útil para Electron/Flatpak)
        for (i = 0; i < candidatos.length; i++) {
            var sc = String(candidatos[i].startupClass || "").toLowerCase()
            if (sc.length > 0 && (sc === c || normalizar(sc) === cn))
                return candidatos[i]
        }

        // 3. Último segmento del appId contra el del ID o StartupWMClass
        //    Resuelve casos como ai.elementlabs.lmstudio -> ai.lmstudio.lm-studio
        if (cs.length >= 2) {
            for (i = 0; i < candidatos.length; i++) {
                var entry = candidatos[i]
                var entryId = String(entry.id || "").toLowerCase().replace(/\.desktop$/, "")
                if (segmentoFinal(entryId) === cs
                        || segmentoFinal(entry.startupClass) === cs)
                    return entry
            }
        }

        // 4. Búsqueda heurística integrada de Quickshell
        var heuristica = DesktopEntries.heuristicLookup(claseActual)
        if (heuristica)
            return heuristica

        return null
    }

    Image {
        Layout.preferredWidth: Ui.s(24)
        Layout.preferredHeight: Ui.s(24)
        Layout.alignment: Qt.AlignVCenter

        visible: focusedWindow.iconoFuente.length > 0
        source: focusedWindow.iconoFuente

        sourceSize.width: Ui.s(24)
        sourceSize.height: Ui.s(24)

        fillMode: Image.PreserveAspectFit
    }

    // Respaldo cuando la aplicación no tiene icono o no hay entrada .desktop
    Rectangle {
        Layout.preferredWidth: Ui.s(24)
        Layout.preferredHeight: Ui.s(24)
        Layout.alignment: Qt.AlignVCenter

        visible: focusedWindow.iconoFuente.length === 0 && focusedWindow.tieneVentana
        color: "transparent"
        border.width: Math.max(1, Ui.s(1))
        border.color: "#5A554D"
        radius: Ui.s(1)

        Text {
            anchors.centerIn: parent

            text: focusedWindow.iniciales
            color: "#C8B99F"
            font.family: "monospace"
            font.pixelSize: Ui.s(10)
            font.letterSpacing: Ui.f(0.5)
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        spacing: Ui.s(3)

        Text {
            Layout.fillWidth: true

            text: focusedWindow.titulo
            color: "#C8B99F"
            font.pixelSize: Ui.s(Qt.application.font.pixelSize > 0 ? Qt.application.font.pixelSize : 12)

            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        Text {
            Layout.fillWidth: true

            text: focusedWindow.nombreAplicacion.toUpperCase()
            color: "#A49B8C"
            font.family: "monospace"
            font.pixelSize: Ui.s(10)
            font.letterSpacing: Ui.f(0.6)

            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }
    }
}
