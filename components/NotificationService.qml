import QtQuick
import Quickshell.Services.Notifications

// Servicio de notificaciones del escritorio.
// Actúa como demonio org.freedesktop.Notifications, mantiene el historial,
// las no leídas y la cola de avisos emergentes (toasts).
Item {
    id: servicio
    visible: false

    // Historial: [{ notif: Notification, recibida: ms }, ...] (más reciente primero)
    property var notificaciones: []
    // Avisos visibles: [{ notif, expira, duracion }, ...]
    property var toasts: []
    property int noLeidas: 0
    // Modo "no molestar": las notificaciones se guardan pero no se muestran
    property bool noMolestar: false

    property int maxHistorial: 50
    property int duracionToast: 5000

    signal notificacionRecibida()

    function agregarNotificacion(notif) {
        if (!notif)
            return

        // Mantener viva la notificación mientras esté en el historial
        try {
            notif.tracked = true
        } catch (e) {}

        notif.closed.connect(function() {
            servicio.olvidar(notif)
        })

        var nueva = {
            notif: notif,
            recibida: Date.now()
        }

        var lista = [nueva].concat(servicio.notificaciones)
        while (lista.length > servicio.maxHistorial) {
            const vieja = lista.pop()
            if (vieja && vieja.notif) {
                try {
                    vieja.notif.tracked = false
                } catch (e2) {}
            }
        }

        servicio.notificaciones = lista
        servicio.noLeidas += 1
        servicio.mostrarToast(notif)
    }

    function mostrarToast(notif) {
        var duracion = servicio.duracionToast
        if (notif.urgency === NotificationUrgency.Critical)
            duracion = duracion * 2
        else if (notif.urgency === NotificationUrgency.Low)
            duracion = Math.round(duracion * 0.7)

        var lista = servicio.toasts.filter(function(t) {
            return t.notif !== notif
        })
        lista.push({
            notif: notif,
            expira: Date.now() + duracion,
            duracion: duracion
        })
        servicio.toasts = lista
    }

    function quitarToast(notif) {
        var lista = servicio.toasts.filter(function(t) {
            return t.notif !== notif
        })
        if (lista.length !== servicio.toasts.length)
            servicio.toasts = lista
    }

    // Quita del historial y de los avisos sin cerrar la notificación original
    function olvidar(notif) {
        var hist = servicio.notificaciones
        var nuevaHist = hist.filter(function(e) {
            return e.notif !== notif
        })
        if (nuevaHist.length !== hist.length)
            servicio.notificaciones = nuevaHist

        var toasts = servicio.toasts
        var nuevosToasts = toasts.filter(function(t) {
            return t.notif !== notif
        })
        if (nuevosToasts.length !== toasts.length)
            servicio.toasts = nuevosToasts
    }

    // Descartar una notificación: cierra en la app y la elimina
    function descartar(notif) {
        if (!notif)
            return
        servicio.quitarToast(notif)
        servicio.olvidar(notif)
        try {
            notif.dismiss()
        } catch (e) {}
    }

    function limpiarTodo() {
        const copia = servicio.notificaciones.slice()
        for (let i = 0; i < copia.length; i++) {
            if (copia[i] && copia[i].notif) {
                try {
                    copia[i].notif.dismiss()
                } catch (e) {}
            }
        }
        servicio.notificaciones = []
        servicio.toasts = []
        servicio.noLeidas = 0
    }

    function marcarLeidas() {
        if (servicio.noLeidas !== 0)
            servicio.noLeidas = 0
    }

    // Limpieza periódica de avisos expirados
    Timer {
        id: limpieza

        interval: 400
        repeat: true
        running: servicio.toasts.length > 0

        onTriggered: {
            var ahora = Date.now()
            var restantes = servicio.toasts.filter(function(t) {
                return t.expira > ahora
            })
            if (restantes.length !== servicio.toasts.length)
                servicio.toasts = restantes
        }
    }

    NotificationServer {
        id: servidor

        keepOnReload: false
        persistenceSupported: false
        bodySupported: true
        bodyMarkupSupported: false
        bodyHyperlinksSupported: false
        bodyImagesSupported: false
        actionsSupported: true
        actionIconsSupported: false
        imageSupported: false
        inlineReplySupported: false

        onNotification: function(notification) {
            servicio.agregarNotificacion(notification)
        }
    }
}
