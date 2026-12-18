pragma Singleton
import QtQuick

QtObject {
    id: ui

    // Densidad de referencia: 96 DPI (píxeles lógicos por mm)
    readonly property real referenceDensity: 96 / 25.4

    // Familia tipográfica global de la interfaz (font Departure Mono)
    readonly property string fuente: "Departure Mono"

    // 0 = automático; pon un valor (ej. 1.25) para forzar la escala
    property real manualFactor: 0.0

    // Calculado desde la pantalla por shell.qml
    property real autoFactor: 1.0

    readonly property real factor: {
        if (manualFactor > 0)
            return manualFactor

        // Nunca encoge la UI actual y crece como máximo 1.75x.
        // Se cuantiza a pasos de 0.05 para tamaños estables.
        var f = Math.max(1.0, Math.min(1.75, autoFactor))
        return Math.round(f * 20) / 20
    }

    // Tamaño escalado redondeado a píxel entero
    function s(px) {
        return Math.round(px * factor)
    }

    // Tamaño escalado sin redondear (para fuentes/letterSpacing)
    function f(px) {
        return px * factor
    }

    // Normaliza saltos de línea y elimina caracteres de control o no imprimibles
    function unaLinea(texto) {
        if (!texto)
            return ""
        return String(texto)
            .replace(/[\r\n\t\u2028\u2029]+/g, " ")
            .replace(/[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060\uFEFF\uFFFC\uFFFD\uE000-\uF8FF]/g, "")
            .replace(/[\uDB80-\uDBFF][\uDC00-\uDFFF]/g, "")
            .replace(/\s+/g, " ")
            .trim()
    }
}
