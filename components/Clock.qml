
import QtQuick

Text {
    id: reloj

    font.family: Ui.fuente

    // Hora inicial
    text: Qt.formatDateTime(new Date(), "HH:mm")

    // Actualización periódica
    Timer {
        interval: 1000
        running: true
        repeat: true

        onTriggered: {
            reloj.text = Qt.formatDateTime(new Date(), "HH:mm")
        }
    }
}
