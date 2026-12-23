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

    // Nombre de la pantalla de la barra; vacío = mostrar en cualquier pantalla
    property string pantalla: ""

    property var ventana: Hyprland.activeToplevel

    // AppId de Wayland; si viene vacío, se usa la clase reportada por Hyprland
    property string clase: {
        var appId = ventana?.wayland?.appId ?? ""
        if (appId.length > 0)
            return appId
        return ventana?.lastIpcObject?.class ?? ""
    }

    property string claseInicial: ventana?.lastIpcObject?.initialClass ?? ""

    property string steamAppId: {
        var m = String(clase || "").match(/^steam_app_(\d+)$/i)
        if (m)
            return m[1]
        m = String(claseInicial || "").match(/^steam_app_(\d+)$/i)
        return m ? m[1] : ""
    }

    property bool enEstaPantalla: pantalla.length === 0
        || (ventana?.monitor?.name ?? "") === pantalla

    property bool tieneVentana: !!ventana && clase.length > 0 && enEstaPantalla

    // Búsqueda de la entrada .desktop correspondiente
    property var aplicacion: {
        var entries = DesktopEntries.applications.values
        var encontrada = buscarAplicacion(clase, entries, steamAppId, ventana?.title ?? "")
        if (!encontrada && claseInicial.length > 0 && claseInicial !== clase)
            encontrada = buscarAplicacion(claseInicial, entries, steamAppId, ventana?.title ?? "")
        return encontrada
    }

    property string nombreAplicacion: {
        if (aplicacion?.name)
            return aplicacion.name
        if (steamAppId.length > 0 && titulo.length > 0 && titulo !== "Sin ventana")
            return titulo
        return clase.length > 0 ? clase : "Aplicación desconocida"
    }

    property string titulo: {
        var t = ventana?.title ?? ""
        if (t.length > 0)
            return t
        return aplicacion?.name ?? "Sin ventana"
    }

    function resolverIcono(nombreIcono) {
        var ico = String(nombreIcono || "")
        if (ico.length === 0)
            return ""
        if (ico.charAt(0) === "/")
            return "file://" + ico
        return Quickshell.iconPath(ico, true)
    }

    property string iconoFuente: {
        var steamIcon = steamAppId.length > 0
            ? resolverIcono("steam_icon_" + steamAppId)
            : ""

        if (aplicacion && aplicacion.icon) {
            // Si la entrada de Steam usa el icono genérico "steam" pero existe uno específico del juego, priorizarlo
            if (steamIcon.length > 0 && String(aplicacion.icon).toLowerCase() === "steam")
                return steamIcon
            var path = resolverIcono(aplicacion.icon)
            if (path.length > 0)
                return path
        }

        if (steamIcon.length > 0)
            return steamIcon

        // Respaldo directo por clase en el tema de iconos (juegos nativos, Lutris, etc.)
        if (clase.length > 0) {
            var sinExt = sinSufijoEjecutable(clase)
            var candidatos = [clase, clase.toLowerCase(), sinExt, sinExt.toLowerCase()]
            for (var i = 0; i < candidatos.length; i++) {
                var c = candidatos[i]
                if (!c || c.length === 0)
                    continue
                var p = resolverIcono(c)
                if (p.length > 0)
                    return p
            }
        }

        return ""
    }

    property string iniciales: {
        var baseTexto = aplicacion?.name
            ?? (steamAppId.length > 0 && titulo.length > 0 ? titulo : clase)
        var base = String(baseTexto || "").replace(/[^A-Za-z0-9ÁÉÍÓÚÜÑáéíóúüñ]/g, "")
        if (base.length === 0)
            return "?"
        return base.slice(0, 2).toUpperCase()
    }

    function normalizar(texto) {
        return String(texto || "").toLowerCase().replace(/[^a-z0-9]/g, "")
    }

    function sinSufijoEjecutable(texto) {
        return String(texto || "").replace(/\.(exe|x86_64|x86|bin)$/i, "").replace(/(_linux|-bin)$/i, "")
    }

    // Último segmento de un identificador (p. ej. "org.gnome.Nautilus" -> "nautilus")
    function segmentoFinal(texto) {
        var partes = String(texto || "").toLowerCase().split(/[.\/]/).filter(function(p) {
            return p.length > 0
        })
        return partes.length > 0 ? normalizar(partes[partes.length - 1]) : ""
    }

    function buscarPorSteamAppId(appId, candidatos) {
        if (!appId || appId.length === 0)
            return null

        var iconObjetivo = "steam_icon_" + appId
        var rxExec = new RegExp("(?:rungameid/|applaunch\\s+)" + appId + "(?:\\D|$)", "i")
        var mejor = null
        var mejorPuntaje = -1

        for (var i = 0; i < candidatos.length; i++) {
            var e = candidatos[i]
            if (!e)
                continue

            var ico = String(e.icon || "").toLowerCase()
            var execTxt = String(e.execString || "")
            if (execTxt.length === 0 && e.command && e.command.length)
                execTxt = e.command.join(" ")

            if (ico !== iconObjetivo && !rxExec.test(execTxt))
                continue

            // Priorizar entradas visibles y con icono propio (evita stubs ocultos de Discord)
            var puntaje = (e.noDisplay ? 0 : 4)
                + (ico.length > 0 ? 2 : 0)
                + (ico === iconObjetivo ? 1 : 0)
            if (puntaje > mejorPuntaje) {
                mejor = e
                mejorPuntaje = puntaje
            }
        }
        return mejor
    }

    function buscarAplicacion(claseActual, entries, appId, tituloVentana) {
        var c = String(claseActual || "").toLowerCase()
        if (c.length === 0)
            return null

        var candidatos = entries ?? []
        var sinExtRaw = sinSufijoEjecutable(c)
        var cn = normalizar(c)
        var sinExt = normalizar(sinExtRaw)
        var cs = segmentoFinal(sinExtRaw)
        var i

        // 0. Juegos de Steam (steam_app_<appid>)
        if (appId && appId.length > 0) {
            var steamEntry = buscarPorSteamAppId(appId, candidatos)
            if (steamEntry)
                return steamEntry
        }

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

        // 3. Sin sufijos ejecutables (.exe, _linux, etc.) contra ID, StartupWMClass o nombre
        if (sinExt.length >= 2 && sinExt !== cn) {
            for (i = 0; i < candidatos.length; i++) {
                var ent = candidatos[i]
                var entId = normalizar(String(ent.id || "").replace(/\.desktop$/, ""))
                var entSc = normalizar(ent.startupClass || "")
                var entName = normalizar(ent.name || "")
                if (entId === sinExt || entSc === sinExt || entName === sinExt)
                    return ent
            }
        }

        // 4. Último segmento del appId contra el del ID o StartupWMClass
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

        // 5. Respaldo por título de ventana (útil para juegos Wine/Proton o steam_app_default)
        var tn = normalizar(tituloVentana)
        if (tn.length >= 3) {
            var mejorPorTitulo = null
            var puntajeTitulo = -1
            for (i = 0; i < candidatos.length; i++) {
                var te = candidatos[i]
                if (!te || normalizar(te.name) !== tn)
                    continue
                var pt = (te.noDisplay ? 0 : 2) + (te.icon ? 1 : 0)
                if (pt > puntajeTitulo) {
                    mejorPorTitulo = te
                    puntajeTitulo = pt
                }
            }
            if (mejorPorTitulo)
                return mejorPorTitulo
        }

        // 6. Búsqueda heurística integrada de Quickshell
        if (!/\.exe$/i.test(c)) {
            var heuristica = DesktopEntries.heuristicLookup(claseActual)
            if (heuristica)
                return heuristica
        }

        return null
    }

    Image {
        id: iconoApp

        Layout.preferredWidth: Ui.s(24)
        Layout.preferredHeight: Ui.s(24)
        Layout.alignment: Qt.AlignVCenter

        visible: focusedWindow.iconoFuente.length > 0 && status !== Image.Error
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

        visible: !iconoApp.visible && focusedWindow.tieneVentana
        color: "transparent"
        border.width: Math.max(1, Ui.s(1))
        border.color: Theme.colLine
        radius: Ui.s(1)

        Text {
            anchors.centerIn: parent

            text: focusedWindow.iniciales
            color: Theme.colText
            font.family: Ui.fuente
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
            color: Theme.colText
            font.family: Ui.fuente
            font.pixelSize: Ui.s(Qt.application.font.pixelSize > 0 ? Qt.application.font.pixelSize : 12)

            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }

        Text {
            Layout.fillWidth: true

            text: focusedWindow.nombreAplicacion.toUpperCase()
            color: Theme.colMuted
            font.family: Ui.fuente
            font.pixelSize: Ui.s(10)
            font.letterSpacing: Ui.f(0.6)

            elide: Text.ElideRight
            wrapMode: Text.NoWrap
        }
    }
}
