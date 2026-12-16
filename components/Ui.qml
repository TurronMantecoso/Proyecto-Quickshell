pragma Singleton
import QtQuick

QtObject {
    id: ui

    // Densidad de referencia: 96 DPI (píxeles lógicos por mm)
    readonly property real referenceDensity: 96 / 25.4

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
}
